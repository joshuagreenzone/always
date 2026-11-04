<?php
// Temporary tables shadow application tables; no live data is changed.
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/unregistered_qr.php';
$db = (new Database())->connect();
foreach ([
    'unregistered_qrs' => 'BottleID INT',
    'bottles' => 'BottleID INT, BottleTypeID INT',
    'order_delivery_transaction' => 'ODTID INT, BottleID INT, OrderID INT, DeliveryID INT',
    'pickup' => 'PickUpID INT, DeliveryID INT',
    'delivery_pickup_transaction' => 'PickUpID INT, BottleID INT',
    'bottle_scan_event' => 'ODTID INT, EventType VARCHAR(30), IsCycleJump INT',
] as $table => $columns) $db->exec("CREATE TEMPORARY TABLE `$table` ($columns)");
$db->exec('INSERT INTO bottles VALUES (1,1),(2,1),(3,2),(4,1);
    INSERT INTO unregistered_qrs VALUES (2),(3);
    INSERT INTO order_delivery_transaction VALUES (10,1,100,200)');
$db->beginTransaction();
try {
    $slot = unregisteredPickupSlot($db, 2, 100, 200);
    if ((int) ($slot['ODTID'] ?? 0) !== 10) throw new RuntimeException('Unknown return did not match outstanding type slot.');
    foreach ([[3,100,200], [4,100,200], [2,999,200], [2,100,999]] as $args) {
        if (unregisteredPickupSlot($db, ...$args)) throw new RuntimeException('Wrong type, registered bottle or wrong order accepted.');
    }
    $db->exec("INSERT INTO bottle_scan_event VALUES (10,'PICKUP_SCAN',1)");
    if (unregisteredPickupSlot($db, 2, 100, 200)) throw new RuntimeException('Outstanding slot was consumed twice.');
    $db->exec('DELETE FROM bottle_scan_event; INSERT INTO pickup VALUES (1,200);
        INSERT INTO delivery_pickup_transaction VALUES (1,1)');
    if (unregisteredPickupSlot($db, 2, 100, 200)) throw new RuntimeException('Already collected slot accepted.');
    echo "Unregistered pickup type, order, quantity and duplicate checks passed.\n";
} finally {
    $db->rollBack();
}
