<?php
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/unassigned_pickup.php';
$db = (new Database())->connect();
$db->beginTransaction();
try {
    $rider = (int) $db->query("SELECT AccID FROM account_roles WHERE Role = 'RIDER' LIMIT 1")->fetchColumn();
    $type = (int) $db->query('SELECT BottleTypeID FROM bottle_types LIMIT 1')->fetchColumn();
    $prefix = 'unassigned-test-' . bin2hex(random_bytes(5));
    try {
        saveUnregisteredQr($db, "$prefix-invalid-owner", $rider, $type, true, 'OTHER');
        throw new RuntimeException('Invalid ownership accepted.');
    } catch (InvalidArgumentException $expected) {}
    $exists = $db->prepare('SELECT BottleID FROM bottles WHERE BottleNumber = ?');
    for ($i = 9999; $i >= 0; $i--) {
        $registered = sprintf('A-%04d', $i);
        $exists->execute([$registered]);
        if (!$exists->fetchColumn()) break;
    }
    if ($i < 0) throw new RuntimeException('An unused test QR is required.');
    $db->prepare("INSERT INTO bottles (BottleNumber,BottleTypeID,BottleBrand,BottleRegDateTime,BottleOwner)
        VALUES (?,?,'Test',NOW(),'COMPANY')")->execute([$registered, $type]);
    try {
        saveUnassignedPickupBatch($db, $rider, [[
            'bottleNumber' => $registered, 'bottleTypeId' => $type,
            'bottleOwner' => 'CUSTOMER', 'jumpReason' => 'Must not bypass registered bottle orders',
        ]]);
        throw new RuntimeException('Registered bottle bypassed its assigned-order requirement.');
    } catch (DomainException $expected) {}
    $items = [];
    foreach (['COMPANY', 'CUSTOMER'] as $owner) {
        $items[] = ['bottleNumber' => "$prefix-$owner", 'bottleTypeId' => $type,
            'bottleOwner' => $owner, 'jumpReason' => 'Unregistered collection without an order'];
    }
    $saved = saveUnassignedPickupBatch($db, $rider, $items);
    if ($saved['pickedUpCount'] !== 2) throw new RuntimeException('Batch pickup failed.');
    foreach ($items as $item) {
        $stmt = $db->prepare('SELECT BottleID, BottleOwner FROM bottles WHERE BottleNumber = ?');
        $stmt->execute([$item['bottleNumber']]);
        $row = $stmt->fetch();
        if ($row['BottleOwner'] !== $item['bottleOwner'] || !isUnassignedPickup($db, (int) $row['BottleID'], $rider)) {
            throw new RuntimeException('Owner or orderless pickup history was lost.');
        }
    }
    try {
        saveUnassignedPickupBatch($db, $rider, $items);
        throw new RuntimeException('Duplicate pickup accepted.');
    } catch (DomainException $expected) {}
    $numbers = array_column($items, 'bottleNumber');
    $returned = saveVehicleBatch($db, $rider, 'RETURN', $numbers);
    if ($returned['count'] !== 2) throw new RuntimeException('Orderless collected bottles could not be unloaded.');
    foreach ($numbers as $number) {
        $bottle = getBottleCondition($db, $number);
        if (getBottleCycle($db, $bottle['bottleId'])['CycleStatus'] !== 'RETURNED') {
            throw new RuntimeException('Bottle did not return to station.');
        }
    }
    echo "Orderless batch pickup, Company/Customer ownership, duplicate prevention and unload passed; rolled back.\n";
} finally {
    $db->rollBack();
}
