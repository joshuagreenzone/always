<?php

// Temporary tables shadow application tables. No real orders are modified.
require_once __DIR__ . '/../config/database.php';
$db = (new Database())->connect();
foreach ([
    'customers' => 'CustomerID INT, CustomerName VARCHAR(50), CustomerAddress VARCHAR(50), CustomerContactNum VARCHAR(20)',
    'orders' => 'OrderID INT, CustomerID INT, OrderDateTime DATETIME, OrderStatus VARCHAR(30), PaymentStatus VARCHAR(30), Notes TEXT',
    'delivery' => 'DeliveryID INT, OrderID INT, AccID INT, DeliveryDateTime DATETIME, DeliveryStatus VARCHAR(30)',
] as $table => $columns) $db->exec("CREATE TEMPORARY TABLE `$table` ($columns)");
$db->exec("INSERT INTO customers VALUES (1,'Test customer','','');
    INSERT INTO orders VALUES (41,1,NOW(),'READY','UNPAID','');
    INSERT INTO delivery VALUES (38,41,2,NOW(),'CANCELLED'),(39,41,2,NOW(),'ASSIGNED'),
        (40,41,2,NOW(),'DELETED'),(41,41,3,NOW(),'ASSIGNED')");
$paths = [__DIR__ . '/../api/rider/get_order_details.php'];
if (isset($argv[1])) $paths[] = $argv[1];
foreach ($paths as $path) {
    $source = file_get_contents($path);
    if (!preg_match('/\$sql = "(.*?)";/s', $source, $match)) throw new RuntimeException('Order query missing.');
    $stmt = $db->prepare($match[1]);
    $stmt->execute([':orderId' => 41, ':accId' => 2]);
    $row = $stmt->fetch(PDO::FETCH_ASSOC);
    if ((int) ($row['DeliveryID'] ?? 0) !== 39 || $row['DeliveryStatus'] !== 'ASSIGNED') {
        throw new RuntimeException('Edited order used an old or another rider assignment.');
    }
    $stmt->execute([':orderId' => 41, ':accId' => 999]);
    if ($stmt->fetch()) throw new RuntimeException('Unassigned rider could view the delivery.');
}
$db->exec("UPDATE delivery SET DeliveryStatus = 'CANCELLED' WHERE DeliveryID = 39");
$stmt->execute([':orderId' => 41, ':accId' => 2]);
if ($stmt->fetch()) throw new RuntimeException('Cancelled delivery remained available.');
echo "Edited order selects current delivery; cancelled/deleted and other rider assignments excluded. No real orders changed.\n";
