<?php

// Nonstandard QR values remain identifiable even though workflow foreign keys
// use a shared bottles row. Previewing a QR never creates either record.
function isUnregisteredQr(string $number): bool
{
    return preg_match('/\A(?:A|RG|SG)-[0-9]{4}\z/i', $number) !== 1;
}

function validateScanQr(string $number): void
{
    if ($number === '' || mb_strlen($number, 'UTF-8') > 200) {
        throw new InvalidArgumentException('QR values must contain 1 to 200 characters.');
    }
}

// Resolve an unregistered return against one outstanding bottle of the same
// type. The pickup event retains both the actual BottleID and original ODTID;
// delivery history is never rewritten to pretend this QR was delivered.
function unregisteredPickupSlot(PDO $db, int $bottleId, int $orderId, int $deliveryId): ?array
{
    $stmt = $db->prepare('SELECT 1 FROM unregistered_qrs u WHERE u.BottleID = ?
        AND NOT EXISTS (SELECT 1 FROM order_delivery_transaction t WHERE t.BottleID = u.BottleID)');
    $stmt->execute([$bottleId]);
    if (!$stmt->fetchColumn()) return null;
    $stmt = $db->prepare('SELECT BottleTypeID FROM bottles WHERE BottleID = ?');
    $stmt->execute([$bottleId]);
    $typeId = (int) $stmt->fetchColumn();
    $stmt = $db->prepare("SELECT odt.ODTID, odt.BottleID
        FROM order_delivery_transaction odt
        JOIN bottles original ON original.BottleID = odt.BottleID
        WHERE original.BottleTypeID = ? AND odt.OrderID = ? AND odt.DeliveryID = ?
          AND NOT EXISTS (SELECT 1 FROM pickup p JOIN delivery_pickup_transaction dpt
              ON dpt.PickUpID = p.PickUpID WHERE p.DeliveryID = odt.DeliveryID AND dpt.BottleID = odt.BottleID)
          AND NOT EXISTS (SELECT 1 FROM bottle_scan_event e WHERE e.ODTID = odt.ODTID
              AND ((e.EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN') AND e.IsCycleJump = 1)
                  OR e.EventType = 'PICKUP_SCAN'))
        ORDER BY odt.ODTID LIMIT 1 FOR UPDATE");
    $stmt->execute([$typeId, $orderId, $deliveryId]);
    return $stmt->fetch(PDO::FETCH_ASSOC) ?: null;
}

function unregisteredQrPreview(string $number, bool $allowStandard = true): ?array
{
    validateScanQr($number);
    return ($allowStandard || isUnregisteredQr($number)) ? [
        'bottleId' => 0, 'bottleNumber' => $number, 'condition' => 'HEALTHY',
        'isUnregistered' => true, 'isNewUnregistered' => true,
    ] : null;
}

// The caller owns the batch transaction, including rollback on any validation
// failure. Unique BottleNumber serializes concurrent first saves of one QR.
function saveUnregisteredQr(PDO $db, string $number, int $accId, int $typeId = 0, bool $allowStandard = true, ?string $bottleOwner = null): void
{
    if ($bottleOwner !== null && !in_array($bottleOwner, ['COMPANY', 'CUSTOMER'], true)) {
        throw new InvalidArgumentException('Choose Company or Customer as the bottle owner.');
    }
    validateScanQr($number);
    if (!isUnregisteredQr($number) && !$allowStandard) return;
    if (!$db->inTransaction()) throw new LogicException('QR saves require a batch transaction.');
    $stmt = $db->prepare('SELECT BottleID, BottleTypeID FROM bottles WHERE BottleNumber = ? FOR UPDATE');
    $stmt->execute([$number]);
    $bottle = $stmt->fetch(PDO::FETCH_ASSOC);
    $id = $bottle['BottleID'] ?? null;
    if (!$id || empty($bottle['BottleTypeID'])) {
        $stmt = $db->prepare('SELECT BottleTypeID FROM bottle_types WHERE BottleTypeID = ?');
        $stmt->execute([$typeId]);
        if (!$stmt->fetchColumn()) throw new InvalidArgumentException('Choose a valid bottle type for QR ' . $number . '.');
    } elseif ($typeId > 0 && $typeId !== (int) $bottle['BottleTypeID']) {
        throw new DomainException('The bottle type changed. Remove this QR and scan it again.');
    }
    if (!$id) {
        $stmt = $db->prepare("INSERT INTO bottles
            (BottleNumber, BottleTypeID, BottleBrand, BottleRegDateTime, BottleOwner)
            VALUES (?, ?, 'Unregistered QR', NOW(), ?)");
        $stmt->execute([$number, $typeId, $bottleOwner ?? 'COMPANY']);
        $id = (int) $db->lastInsertId();
    } elseif (empty($bottle['BottleTypeID'])) {
        $db->prepare('UPDATE bottles SET BottleTypeID = ? WHERE BottleID = ?')->execute([$typeId, $id]);
    }
    // Keep initially missing company codes too, without tagging registered stock.
    if ($bottle && !empty($bottle['BottleTypeID']) && !isUnregisteredQr($number)) return;
    $stmt = $db->prepare('INSERT INTO unregistered_qrs (BottleID, QrValue, FirstSavedBy)
        VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE BottleID = VALUES(BottleID)');
    $stmt->execute([$id, $number, $accId]);
}

function isUnassignedPickup(PDO $db, int $id, int $accId): bool
{
    $stmt = $db->prepare('SELECT e.EventType, e.OrderID, e.DeliveryID, e.AccID
        FROM bottle_scan_event e JOIN unregistered_qrs u ON u.BottleID = e.BottleID
        WHERE e.BottleID = ? ORDER BY e.ScanDateTime DESC, e.ScanEventID DESC LIMIT 1');
    $stmt->execute([$id]);
    $event = $stmt->fetch(PDO::FETCH_ASSOC);
    return $event && $event["EventType"] === "PICKUP_SCAN" && (int) $event["AccID"] === $accId
        && $event["OrderID"] === null && $event["DeliveryID"] === null;
}