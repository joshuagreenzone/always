<?php

require_once __DIR__ . '/../services/scan_transition.php';

foreach (SCAN_EXPECTED_PREVIOUS as $event => $expected) {
    $transition = firstScanTransition($event);
    if ($transition['isCycleJump'] !== false ||
        $transition['previousScanEventId'] !== null ||
        $transition['previousEventType'] !== null ||
        $transition['expectedPreviousEventType'] !== $expected) {
        throw new RuntimeException('Invalid first scan transition for ' . $event);
    }
}

try {
    firstScanTransition('INVALID');
    throw new RuntimeException('Invalid scan type was accepted.');
} catch (InvalidArgumentException $e) {
    // Invalid event types must still be rejected.
}
echo "First scan transition checks passed.\n";
