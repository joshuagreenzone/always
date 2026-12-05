<?php

const SCAN_EXPECTED_PREVIOUS = [
    'LOAD_SCAN' => 'REFILL_SCAN',
    'DELIVERY_SCAN' => 'LOAD_SCAN',
    'PICKUP_SCAN' => 'DELIVERY_SCAN',
    'UNLOAD_SCAN' => 'PICKUP_SCAN',
    'REFILL_SCAN' => 'UNLOAD_SCAN',
];

function firstScanTransition(string $eventType): array
{
    if (!isset(SCAN_EXPECTED_PREVIOUS[$eventType])) {
        throw new InvalidArgumentException('Invalid scan type.');
    }
    return [
        'isCycleJump' => false,
        'previousScanEventId' => null,
        'previousEventType' => null,
        'expectedPreviousEventType' => SCAN_EXPECTED_PREVIOUS[$eventType],
    ];
}

function requireRiderScanOwnership(PDO $db, int $bottleId, string $eventType, int $accId): void
{
    if (!in_array($eventType, ['LOAD_SCAN', 'DELIVERY_SCAN', 'PICKUP_SCAN', 'UNLOAD_SCAN'], true)) return;
    $stmt = $db->prepare('SELECT EventType, AccID,
        (ScanDateTime >= CURRENT_TIMESTAMP(6) - INTERVAL 8 HOUR
            AND ScanDateTime <= CURRENT_TIMESTAMP(6)) AS WithinDuplicateWindow
        FROM bottle_scan_event WHERE BottleID = ?
        ORDER BY ScanDateTime DESC, ScanEventID DESC LIMIT 1');
    $stmt->execute([$bottleId]);
    $previous = $stmt->fetch(PDO::FETCH_ASSOC);
    if (!$previous || (int) $previous['WithinDuplicateWindow'] !== 1) return;
    if ($eventType === 'PICKUP_SCAN' && $previous['EventType'] === 'PICKUP_SCAN') {
        $rider = $db->prepare('SELECT AccName, AccUsername FROM accounts WHERE AccID = ?');
        $rider->execute([$previous['AccID']]);
        $account = $rider->fetch(PDO::FETCH_ASSOC) ?: [];
        $name = trim((string) ($account['AccName'] ?? ''));
        $username = trim((string) ($account['AccUsername'] ?? ''));
        $label = $name !== '' && $username !== '' ? "$name ($username)" : ($name !== '' ? $name : $username);
        throw new DomainException($label !== ''
            ? "This bottle has already been picked up by $label."
            : 'This bottle has already been picked up.');
    }
    if ($eventType === 'PICKUP_SCAN' && $previous['EventType'] === 'UNLOAD_SCAN') {
        throw new DomainException('This bottle has already been returned to the station. It cannot be picked up again for the previous delivery.');
    }
    if ((int) $previous['AccID'] === $accId || $previous['AccID'] === null) return;
    $messages = [
        'LOAD_SCAN' => "This bottle is already loaded in another rider's vehicle.",
        'DELIVERY_SCAN' => 'This bottle has already been delivered by another rider.',
        'PICKUP_SCAN' => "This bottle has already been picked up by another rider and is in that rider's vehicle.",
        'UNLOAD_SCAN' => 'This bottle has already been returned to the station by another rider.',
    ];
    if ($previous['EventType'] === $eventType) throw new DomainException($messages[$eventType]);
    if ($eventType === 'UNLOAD_SCAN' && $previous['EventType'] === 'PICKUP_SCAN') {
        throw new DomainException("This bottle was picked up by another rider. That rider must return it to the station.");
    }
}

function scanTransition(PDO $db, int $bottleId, string $eventType): array
{
    if (!isset(SCAN_EXPECTED_PREVIOUS[$eventType])) {
        throw new InvalidArgumentException('Unknown scan event type.');
    }
    $stmt = $db->prepare('SELECT ScanEventID, EventType,
        (ScanDateTime >= CURRENT_TIMESTAMP(6) - INTERVAL 8 HOUR
            AND ScanDateTime <= CURRENT_TIMESTAMP(6)) AS WithinDuplicateWindow
        FROM bottle_scan_event
        WHERE BottleID = ? ORDER BY ScanDateTime DESC, ScanEventID DESC LIMIT 1');
    $stmt->execute([$bottleId]);
    $previous = $stmt->fetch(PDO::FETCH_ASSOC) ?: null;
    // A repeated step is a duplicate before considering skipped cycle steps.
    // Use the database clock, matching the clock used to persist scan events.
    if ($previous && $previous['EventType'] === $eventType && (int) $previous['WithinDuplicateWindow'] === 1) {
        throw new DomainException('Duplicate scan: this bottle was already scanned for this process within the last 8 hours.');
    }
    $expected = SCAN_EXPECTED_PREVIOUS[$eventType];
    $jump = $previous && $previous['EventType'] !== $expected;
    return [
        'isCycleJump' => $jump,
        'previousScanEventId' => $previous ? (int) $previous['ScanEventID'] : null,
        'previousEventType' => $previous['EventType'] ?? null,
        'expectedPreviousEventType' => $expected,
    ];
}

function requireScanTransition(PDO $db, int $bottleId, string $eventType, $reason, $previousId): array
{
    $transition = scanTransition($db, $bottleId, $eventType);
    $actualId = $transition['previousScanEventId'];
    if ($previousId !== null && (!is_numeric($previousId) || (int) $previousId !== ($actualId ?? 0))) {
        throw new DomainException('The bottle was scanned elsewhere. Scan it again to review its latest step.');
    }
    if ($transition['isCycleJump']) {
        if (!is_string($reason) || trim($reason) === '') {
            throw new DomainException('Give a reason for skipping the expected bottle scan step.');
        }
        if (mb_strlen(trim($reason)) > 1000) {
            throw new InvalidArgumentException('The scan jump reason must be 1000 characters or fewer.');
        }
    }
    $transition['jumpReason'] = $transition['isCycleJump'] ? trim($reason) : null;
    return $transition;
}
