<?php
require_once __DIR__ . '/../services/unregistered_qr.php';
function checkQr(bool $ok, string $message): void {
    if (!$ok) throw new RuntimeException($message);
}
foreach (['A-0000', 'RG-0123', 'SG-9999', 'rg-0001'] as $number) {
    checkQr(!isUnregisteredQr($number), 'Supported QR misclassified: ' . $number);
    checkQr(unregisteredQrPreview($number)['isNewUnregistered'], 'Missing standard QR must be accepted by rider scans.');
    checkQr(unregisteredQrPreview($number, true)['bottleId'] === 0, 'Refill must preview missing standard bottles without registering them.');
}
foreach (['external-123', 'RG-other', 'SG', 'A-12345', 'https://bottle/1'] as $number) {
    checkQr(isUnregisteredQr($number), 'External QR misclassified: ' . $number);
    checkQr(unregisteredQrPreview($number)['bottleId'] === 0, 'Preview must not persist a bottle.');
}
foreach (['', str_repeat('x', 201)] as $number) {
    try {
        unregisteredQrPreview($number);
        throw new RuntimeException('Invalid QR accepted.');
    } catch (InvalidArgumentException $e) {}
}
echo "QR classification and preview tests passed.\n";

// Optional development-DB checks; all created rows are rolled back.
if (!in_array('--database', $argv, true)) exit;
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/bottle_cycle.php';
$db = (new Database())->connect();
$db->beginTransaction();
try {
    $rider = (int) $db->query("SELECT AccID FROM account_roles WHERE Role = 'RIDER' LIMIT 1")->fetchColumn();
    checkQr($rider > 0, 'A rider fixture is required.');
    $number = 'external-' . bin2hex(random_bytes(8));
    $type = (int) $db->query('SELECT BottleTypeID FROM bottle_types LIMIT 1')->fetchColumn();
    foreach ([0, -1] as $invalidType) {
        try {
            saveUnregisteredQr($db, $number, $rider, $invalidType);
            throw new RuntimeException('An external QR without a valid type was accepted.');
        } catch (InvalidArgumentException $e) {}
    }
    $db->exec('SAVEPOINT before_qr');
    // Refill may register an unused standard-format QR at final confirmation.
    $standard = null;
    $exists = $db->prepare('SELECT BottleID FROM bottles WHERE BottleNumber = ?');
    for ($i = 9999; $i >= 0; $i--) {
        $candidate = sprintf('A-%04d', $i);
        $exists->execute([$candidate]);
        if (!$exists->fetchColumn()) { $standard = $candidate; break; }
    }
    checkQr($standard !== null, 'An unused standard bottle number is required.');
    saveUnregisteredQr($db, $standard, $rider, $type, true);
    $exists->execute([$standard]);
    $standardId = (int) $exists->fetchColumn();
    checkQr($standardId > 0, 'Confirmed refill did not register the standard bottle.');
    $tracked = $db->prepare('SELECT BottleID FROM unregistered_qrs WHERE QrValue = ?');
    $tracked->execute([$standard]);
    checkQr((int) $tracked->fetchColumn() === $standardId, 'Missing company code was not tracked separately.');
    saveUnregisteredQr($db, $standard, $rider, $type, true);
    $exists->execute([$standard]);
    checkQr((int) $exists->fetchColumn() === $standardId, 'Repeated registration changed bottle identity.');
    $db->exec('ROLLBACK TO SAVEPOINT before_qr');
    $exists->execute([$standard]);
    checkQr(!$exists->fetchColumn(), 'Failed batch rollback left standard registration behind.');
    $standardBatch = saveVehicleBatch($db, $rider, 'LOAD', [$standard], [strtolower($standard) => [
        'jumpReason' => 'Company bottle first encountered at loading',
        'previousScanEventId' => null, 'bottleTypeId' => $type,
    ]]);
    checkQr($standardBatch['count'] === 1, 'Missing company bottle could not be loaded.');
    $tracked->execute([$standard]);
    $standardId = (int) $tracked->fetchColumn();
    checkQr($standardId > 0, 'Loading did not track the missing company bottle.');
    checkQr(hasDeliveryLoadException($db, $standardId, $rider),
        'An audited unregistered loading must allow delivery without a refill record.');
    checkQr(!hasDeliveryLoadException($db, $standardId, $rider + 1000000),
        'A loading exception must not transfer to another rider.');
    $db->prepare('UPDATE bottle_scan_event SET IsCycleJump = 0 WHERE BottleID = ?')->execute([$standardId]);
    checkQr(!hasDeliveryLoadException($db, $standardId, $rider),
        'An ordinary load must not bypass refill checks.');
    $db->prepare('UPDATE bottle_scan_event SET IsCycleJump = 1 WHERE BottleID = ?')->execute([$standardId]);
    $unloaded = saveVehicleBatch($db, $rider, 'RETURN', [$standard], [strtolower($standard) => [
        'jumpReason' => 'Return initially unregistered bottle to station',
    ]]);
    checkQr($unloaded['count'] === 1 && getBottleCycle($db, $standardId)['CycleStatus'] === 'RETURNED',
        'Initially unregistered company bottle could not be unloaded.');
    checkQr(!hasDeliveryLoadException($db, $standardId, $rider),
        'An old loading exception must expire after the next scan.');
    $db->exec('ROLLBACK TO SAVEPOINT before_qr');
    $saved = saveVehicleBatch($db, $rider, 'LOAD', [$number], [strtolower($number) => [
        'jumpReason' => 'External bottle entered at loading', 'previousScanEventId' => null,
        'bottleTypeId' => $type,
    ]]);
    checkQr($saved['count'] === 1, 'External bottle was not loaded.');
    $stmt = $db->prepare('SELECT BottleID FROM unregistered_qrs WHERE QrValue = ?');
    $stmt->execute([$number]);
    $id = (int) $stmt->fetchColumn();
    checkQr($id > 0, 'Confirmed batch did not record the external QR.');
    $typeStmt = $db->prepare('SELECT BottleTypeID FROM bottles WHERE BottleID = ?');
    $typeStmt->execute([$id]);
    checkQr((int) $typeStmt->fetchColumn() === $type, 'Selected bottle type was not saved.');
    saveUnregisteredQr($db, $number, $rider);
    $stmt = $db->prepare('SELECT COUNT(*) FROM unregistered_qrs WHERE QrValue = ?');
    $stmt->execute([$number]);
    checkQr((int) $stmt->fetchColumn() === 1, 'Repeated scans duplicated the QR.');
    checkQr(getBottleCycle($db, $id)['CycleStatus'] === 'LOADED', 'QR did not enter the bottle workflow.');
    $db->exec('ROLLBACK TO SAVEPOINT before_qr');
    $stmt->execute([$number]);
    checkQr((int) $stmt->fetchColumn() === 0, 'Rolling back a batch left the QR behind.');
    echo "QR batch persistence and rollback tests passed.\n";
} finally {
    $db->rollBack();
}
