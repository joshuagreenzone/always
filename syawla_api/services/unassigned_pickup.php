<?php

require_once __DIR__ . '/bottle_cycle.php';

// Caller owns the transaction. No order/payment/delivery records are invented.
function saveUnassignedPickupBatch(PDO $db, int $accId, array $bottles): array
{
    if (!$db->inTransaction()) throw new LogicException('Pickup requires a transaction.');
    requireCycleRider($db, $accId);
    if (!$bottles || count($bottles) > 200) throw new InvalidArgumentException('Scan 1 to 200 bottles.');
    $db->prepare('SELECT AccID FROM accounts WHERE AccID = ? FOR UPDATE')->execute([$accId]);
    $normalized = [];
    foreach ($bottles as $item) {
        if (!is_array($item)) throw new InvalidArgumentException('Invalid pickup bottle.');
        $number = trim((string) ($item['bottleNumber'] ?? ''));
        validateScanQr($number);
        $key = strtolower($number);
        if (isset($normalized[$key])) throw new InvalidArgumentException('Duplicate bottle: ' . $number);
        $item['bottleNumber'] = $number;
        $normalized[$key] = $item;
    }
    ksort($normalized);
    foreach ($normalized as $item) {
        $number = $item['bottleNumber'];
        saveUnregisteredQr($db, $number, $accId, (int) ($item['bottleTypeId'] ?? 0), true, $item['bottleOwner'] ?? null);
        $bottle = getBottleCondition($db, $number, true);
        $id = $bottle['bottleId'];
        $eligible = $db->prepare('SELECT 1 FROM bottles b WHERE b.BottleID = ?
            AND NOT EXISTS (SELECT 1 FROM order_delivery_transaction odt WHERE odt.BottleID = b.BottleID)');
        $eligible->execute([$id]);
        if (!$eligible->fetchColumn()) throw new DomainException("Bottle $number must be picked up through its assigned order.");
        requireHealthyBottle($db, $id, true);
        requireRiderScanOwnership($db, $id, 'PICKUP_SCAN', $accId);
        $cycle = getBottleCycle($db, $id);
        if ($cycle && in_array($cycle['CycleStatus'], ['LOADED', 'COLLECTED'], true) && (int) $cycle['AccID'] !== $accId) {
            throw new DomainException("Bottle $number is in another rider's vehicle.");
        }
        $transition = requireScanTransition($db, $id, 'PICKUP_SCAN', $item['jumpReason'] ?? null,
            array_key_exists('previousScanEventId', $item) ? ($item['previousScanEventId'] ?? 0) : null);
        $gps = [];
        foreach (['latitude' => 90, 'longitude' => 180, 'accuracy' => null] as $field => $limit) {
            $value = $item[$field] ?? null;
            if ($value === null) throw new InvalidArgumentException('Pickup location and accuracy are required.');
            if ($value !== null && (!is_numeric($value) || !is_finite((float) $value)
                || ($limit !== null ? abs((float) $value) > $limit : (float) $value < 0))) {
                throw new InvalidArgumentException('Invalid pickup location.');
            }
            $gps[] = $value;
        }
        $stmt = $db->prepare("INSERT INTO bottle_scan_event
            (BottleID, AccID, EventType, IsCycleJump, PreviousScanEventID, ExpectedPreviousEventType,
             JumpReason, ScanDateTime, Latitude, Longitude, LocationAccuracy)
            VALUES (?, ?, 'PICKUP_SCAN', ?, ?, ?, ?, CURRENT_TIMESTAMP, ?, ?, ?)");
        $stmt->execute([$id, $accId, (int) $transition['isCycleJump'], $transition['previousScanEventId'],
            $transition['expectedPreviousEventType'], $transition['jumpReason'], ...$gps]);
        setBottleCycle($db, $id, 'COLLECTED', $accId);
    }
    return ['unassignedPickup' => true, 'pickedUpCount' => count($normalized)];
}
