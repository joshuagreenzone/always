<?php

// Temporary tables shadow live tables; this test saves no application records.
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/scan_transition.php';
$testDb = (new Database())->connect();
$testDb->exec('CREATE TEMPORARY TABLE accounts (AccID INT, AccName VARCHAR(100), AccUsername VARCHAR(100))');
$testDb->exec('CREATE TEMPORARY TABLE bottles (BottleID INT, BottleNumber VARCHAR(50))');
$testDb->exec('CREATE TEMPORARY TABLE bottle_scan_event
    (ScanEventID INT, BottleID INT, AccID INT, EventType VARCHAR(30), ScanDateTime DATETIME,
     ODTID INT, IsCycleJump INT)');
$testDb->exec("INSERT INTO accounts VALUES (5, 'Sample Rider', 'rider-test')");
$testDb->exec("INSERT INTO bottles VALUES (1, 'TEST-PICKUP')");
$testDb->exec("INSERT INTO bottle_scan_event (ScanEventID, BottleID, AccID, EventType, ScanDateTime)
    VALUES (1, 1, 5, 'PICKUP_SCAN', CURRENT_TIMESTAMP)");
$source = file_get_contents(__DIR__ . '/../api/rider/get_pickup_orders.php');
$source = str_replace([
    '<?php', "require_once '../../config/database.php';",
    "require_once __DIR__ . '/../../services/scan_transition.php';",
    '$database = new Database();', '$db = $database->connect();',
], ['', '', '', '', '$db = $testDb;'], $source);
foreach ([2, 5] as $rider) {
    $_GET = ['accId' => $rider, 'bottleNumber' => 'TEST-PICKUP'];
    ob_start();
    eval($source);
    $result = json_decode(ob_get_clean(), true);
    if (http_response_code() !== 409 || ($result['success'] ?? true)
        || ($result['message'] ?? '') !== 'This bottle has already been picked up by Sample Rider (rider-test).') {
        throw new RuntimeException('The pickup lookup did not identify the rider.');
    }
}
// The same old pickup may proceed to reasoned skip validation.
$testDb->exec('UPDATE bottle_scan_event SET ScanDateTime = CURRENT_TIMESTAMP - INTERVAL 72 HOUR');
requireRiderScanOwnership($testDb, 1, 'PICKUP_SCAN', 2);
$transition = requireScanTransition($testDb, 1, 'PICKUP_SCAN', 'Missed scans', null);
if (!$transition['isCycleJump']) throw new RuntimeException('Old pickup did not reach skip validation.');
$testDb->exec('CREATE TEMPORARY TABLE order_delivery_transaction (ODTID INT, DeliveryID INT, OrderID INT, BottleID INT)');
$testDb->exec('CREATE TEMPORARY TABLE pickup (PickUpID INT, DeliveryID INT)');
$testDb->exec('CREATE TEMPORARY TABLE delivery_pickup_transaction (PickUpID INT, BottleID INT)');
$testDb->exec('INSERT INTO order_delivery_transaction VALUES (1, 99, 99, 1)');
foreach (['TEST-PICKUP', 'UNKNOWN'] as $number) {
    $_GET = ['accId' => 2, 'bottleNumber' => $number, 'orderId' => 42, 'deliveryId' => 42];
    ob_start();
    eval($source);
    $result = json_decode(ob_get_clean(), true);
    if (http_response_code() !== 409 || ($result['success'] ?? true)
        || !str_contains($result['message'] ?? '', 'does not belong to Order #42')) {
        throw new RuntimeException('Wrong-order bottle was not explained.');
    }
    if ($number === 'TEST-PICKUP' && !str_contains($result['message'], 'It belongs to Order #99.')) {
        throw new RuntimeException('Actual order was not identified.');
    }
}
echo "Pickup lookup checks passed: named rider, eight-hour rule, wrong order, unknown bottle. No live records changed.\n";
