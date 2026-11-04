<?php

// Development database only; the fixture and every event are rolled back.
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/scan_transition.php';

function checkTransition(bool $ok, string $message): void
{
    if (!$ok) throw new RuntimeException($message);
}

$db = (new Database())->connect();
$db->beginTransaction();
try {
    $type = (int) $db->query('SELECT BottleTypeID FROM bottle_types LIMIT 1')->fetchColumn();
    $account = (int) $db->query('SELECT AccID FROM accounts LIMIT 1')->fetchColumn();
    checkTransition($type > 0 && $account > 0, 'A bottle type and account are required.');
    $number = 'JUMP-TEST-' . bin2hex(random_bytes(6));
    $stmt = $db->prepare('INSERT INTO bottles (BottleNumber, BottleTypeID) VALUES (?, ?)');
    $stmt->execute([$number, $type]);
    $id = (int) $db->lastInsertId();
    $insert = $db->prepare('INSERT INTO bottle_scan_event
        (BottleID, AccID, EventType, IsCycleJump, PreviousScanEventID,
         ExpectedPreviousEventType, JumpReason) VALUES (?, ?, ?, ?, ?, ?, ?)');

    $first = requireScanTransition($db, $id, 'REFILL_SCAN', null, 0);
    checkTransition(!$first['isCycleJump'], 'First refill should be a normal scan.');
    $previousId = null;
    foreach (['REFILL_SCAN', 'LOAD_SCAN', 'DELIVERY_SCAN', 'PICKUP_SCAN', 'UNLOAD_SCAN'] as $eventType) {
        $transition = requireScanTransition($db, $id, $eventType, null, $previousId ?? 0);
        checkTransition(!$transition['isCycleJump'], "Expected normal transition to {$eventType}.");
        $insert->execute([$id, $account, $eventType, 0, $transition['previousScanEventId'],
            $transition['expectedPreviousEventType'], null]);
        $previousId = (int) $db->lastInsertId();
    }
    $jump = scanTransition($db, $id, 'DELIVERY_SCAN');
    checkTransition($jump['isCycleJump'] && $jump['previousEventType'] === 'UNLOAD_SCAN'
        && $jump['expectedPreviousEventType'] === 'LOAD_SCAN', 'Jump classification is wrong.');
    try {
        requireScanTransition($db, $id, 'DELIVERY_SCAN', '   ', $previousId);
        throw new RuntimeException('Blank reason was accepted.');
    } catch (DomainException $e) {
        checkTransition(str_contains($e->getMessage(), 'reason'), 'Wrong reason error.');
    }
    try {
        requireScanTransition($db, $id, 'DELIVERY_SCAN', 'Emergency replacement', $previousId - 1);
        throw new RuntimeException('Stale previous event was accepted.');
    } catch (DomainException $e) {
        checkTransition(str_contains($e->getMessage(), 'Scan it again'), 'Wrong stale-history error.');
    }
    $jump = requireScanTransition($db, $id, 'DELIVERY_SCAN', 'Emergency replacement', $previousId);
    $insert->execute([$id, $account, 'DELIVERY_SCAN', 1, $jump['previousScanEventId'],
        $jump['expectedPreviousEventType'], $jump['jumpReason']]);
    checkTransition((int) $db->query('SELECT COUNT(*) FROM bottle_scan_event WHERE IsCycleJump = 1
        AND JumpReason = \'Emergency replacement\'')->fetchColumn() === 1,
        'Reasoned jump was not persisted.');
    // Freeze the session clock to verify the inclusive eight-hour boundary.
    $db->exec('SET timestamp = 1793404800');
    $db->prepare('UPDATE bottle_scan_event SET PreviousScanEventID = NULL WHERE BottleID = ?')->execute([$id]);
    $db->prepare('DELETE FROM bottle_scan_event WHERE BottleID = ?')->execute([$id]);
    foreach (array_keys(SCAN_EXPECTED_PREVIOUS) as $eventType) {
        $db->prepare('DELETE FROM bottle_scan_event WHERE BottleID = ?')->execute([$id]);
        $db->prepare('INSERT INTO bottle_scan_event (BottleID, AccID, EventType, ScanDateTime)
            VALUES (?, ?, ?, CURRENT_TIMESTAMP)')->execute([$id, $account, $eventType]);
        if ($eventType !== 'REFILL_SCAN') {
            if ($eventType !== 'PICKUP_SCAN') requireRiderScanOwnership($db, $id, $eventType, $account);
            try {
                requireRiderScanOwnership($db, $id, $eventType, $account + 100000);
                throw new RuntimeException('Another rider was allowed to repeat the process.');
            } catch (DomainException $e) {
                checkTransition(str_contains($e->getMessage(), $eventType === 'PICKUP_SCAN' ? 'picked up by' : 'another rider'), 'Wrong ownership message.');
            }
        }
        if ($eventType === 'UNLOAD_SCAN') {
            try {
                requireRiderScanOwnership($db, $id, 'PICKUP_SCAN', $account);
                throw new RuntimeException('A returned bottle was allowed into pickup again.');
            } catch (DomainException $e) {
                checkTransition(str_contains($e->getMessage(), 'returned to the station'), 'Wrong returned message.');
            }
        }
        foreach ([0, 28799, 28800, 28801, 259200] as $seconds) {
            $db->prepare('UPDATE bottle_scan_event SET ScanDateTime = TIMESTAMPADD(SECOND, ?, CURRENT_TIMESTAMP)
                WHERE BottleID = ?')->execute([-$seconds, $id]);
            if ($eventType !== 'REFILL_SCAN') {
                try {
                    requireRiderScanOwnership($db, $id, $eventType, $account + 100000);
                    checkTransition($seconds > 28800, 'Recent cross-rider repeat was allowed.');
                } catch (DomainException $e) {
                    checkTransition($seconds <= 28800, 'Old cross-rider repeat was blocked.');
                }
            }
            try {
                $repeat = scanTransition($db, $id, $eventType);
                checkTransition($seconds > 28800 && $repeat['isCycleJump'], 'Recent repeat was not rejected.');
            } catch (DomainException $e) {
                checkTransition($seconds <= 28800 && str_contains($e->getMessage(), 'Duplicate scan'), 'Wrong duplicate window.');
            }
            if ($seconds <= 28800) {
                try {
                    requireScanTransition($db, $id, $eventType, 'Override attempt', null);
                    throw new RuntimeException('A reason bypassed duplicate protection.');
                } catch (DomainException $e) {
                    checkTransition(str_contains($e->getMessage(), 'Duplicate scan'), 'Wrong save duplicate error.');
                }
            } else {
                $repeat = requireScanTransition($db, $id, $eventType, 'Missed cycle scans', null);
                checkTransition($repeat['isCycleJump'] && $repeat['jumpReason'] === 'Missed cycle scans',
                    'Old repeat must allow a reasoned skip scan.');
            }
        }
    }
    $db->exec('SET timestamp = DEFAULT');
    $db->rollBack();
    echo "Scan transition checks passed; fixtures rolled back.\n";
} finally {
    $db->exec('SET timestamp = DEFAULT');
    if ($db->inTransaction()) $db->rollBack();
}
