<?php
/** Rider billing regression with transactional fixtures, avoiding MySQL temporary-table reopen limits. */
require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/../services/payment_billing.php';
$db = (new Database())->connect();
$db->beginTransaction();
function expectAmount(PDO $db, int $orderId, float $expected, string $case): void
{
    $actual = riderBillableAmount($db, $orderId);
    if (abs($actual - $expected) > 0.001) {
        throw new RuntimeException("{$case}: expected {$expected}, got {$actual}");
    }
    echo "PASS: {$case} ({$actual})\n";
}
try {
    $type = $db->query('SELECT BottleTypeID, Price FROM bottle_types WHERE Price>33.34 LIMIT 1')->fetch();
    $customer = (int) $db->query('SELECT CustomerID FROM customers LIMIT 1')->fetchColumn();
    $rider = (int) $db->query("SELECT AccID FROM account_roles WHERE Role='RIDER' LIMIT 1")->fetchColumn();
    $promo = (int) $db->query('SELECT PromoID FROM promos LIMIT 1')->fetchColumn();
    if (!$type || !$customer || !$rider || !$promo) throw new RuntimeException('Reference fixtures are required.');
    $db->prepare("INSERT INTO orders (CustomerID,BottleTypeID,Quantity,UnitPrice,OrderStatus,PaymentStatus) VALUES (?,?,6,?,'DELIVERED','UNPAID')")
        ->execute([$customer,$type['BottleTypeID'],$type['Price']]);
    $orderId = (int) $db->lastInsertId();
    $db->prepare('INSERT INTO order_items (OrderID,BottleTypeID,Quantity,UnitPrice,LineTotal,PromoID,PromoName,PromoBundleQuantity,PromoBundlePrice,PromoExcessUnitPrice) VALUES (?,?,6,?,205,?,\'Billing regression\',3,100,35)')
        ->execute([$orderId,$type['BottleTypeID'],$type['Price'],$promo]);
    $itemId = (int) $db->lastInsertId();
    $db->prepare("INSERT INTO delivery (OrderID,AccID,DeliveryStatus) VALUES (?,?,'DELIVERED')")->execute([$orderId,$rider]);
    $deliveryId = (int) $db->lastInsertId();
    for ($n=1; $n<=6; $n++) {
        $db->prepare('INSERT INTO bottles (BottleNumber,BottleTypeID) VALUES (?,?)')->execute(['MOB-PROMO-'.bin2hex(random_bytes(8)),$type['BottleTypeID']]);
        $bottleId = (int) $db->lastInsertId();
        $db->prepare('INSERT INTO order_delivery_transaction (OrderID,OrderItemID,DeliveryID,BottleID) VALUES (?,?,?,?)')->execute([$orderId,$itemId,$deliveryId,$bottleId]);
        $odtId = (int) $db->lastInsertId();
        $db->prepare("INSERT INTO bottle_scan_event (BottleID,AccID,EventType,OrderID,DeliveryID,ODTID) VALUES (?,?,'DELIVERY_SCAN',?,?,?)")->execute([$bottleId,$rider,$orderId,$deliveryId,$odtId]);
        $expected = $n<3 ? $n*(float)$type['Price'] : 100+($n-3)*35;
        expectAmount($db,$orderId,$expected,"{$n} delivered bottles use saved promo price");
    }
    if (round(riderBillableAmount($db,$orderId)-205,2)!==0.0 || round(riderBillableAmount($db,$orderId)-100,2)!==105.0) {
        throw new RuntimeException('Full/partial payment balance is incorrect.');
    }
    $db->prepare('UPDATE order_items SET PromoExcessUnitPrice=NULL,LineTotal=200 WHERE OrderID=?')->execute([$orderId]);
    expectAmount($db,$orderId,200,'Older repeating bundle remains unchanged');
    foreach ([40,35,30] as $price) {
        $db->prepare('UPDATE order_items SET PromoBundleQuantity=1,PromoBundlePrice=?,LineTotal=? WHERE OrderID=?')->execute([$price,6*$price,$orderId]);
        expectAmount($db,$orderId,6*$price,"1-for-{$price} remains unchanged");
    }
    $db->prepare('UPDATE order_items SET PromoID=NULL,PromoBundleQuantity=NULL,PromoBundlePrice=NULL,LineTotal=Quantity*UnitPrice WHERE OrderID=?')->execute([$orderId]);
    expectAmount($db,$orderId,6*(float)$type['Price'],'Non-promo delivery remains unchanged');
    $db->prepare('UPDATE order_delivery_transaction SET OrderItemID=NULL WHERE OrderID=?')->execute([$orderId]);
    $db->prepare('DELETE FROM order_items WHERE OrderID=?')->execute([$orderId]);
    expectAmount($db,$orderId,6*(float)$type['Price'],'Legacy orders without items retain unit pricing');
    echo "Promo payment billing passed; all fixtures rolled back.\n";
} finally {
    $db->rollBack();
}
