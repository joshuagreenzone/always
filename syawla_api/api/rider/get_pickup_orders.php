<?php

header('Content-Type: application/json');

require_once '../../config/database.php';
require_once __DIR__ . '/../../services/scan_transition.php';

try {
    $database = new Database();
    $db = $database->connect();

    $accId = isset($_GET['accId']) ? (int) $_GET['accId'] : 0;

    if ($accId <= 0) {
        http_response_code(400);
        echo json_encode([
            'success' => false,
            'message' => 'Invalid rider account.'
        ]);
        exit;
    }

    $bottleNumber = trim((string) ($_GET['bottleNumber'] ?? ''));
    $deliveryFilter = '';
    $params = [':accId' => $accId];
    if ($bottleNumber !== '') {
        // Report a recent pickup before filtering it out of pending orders.
        $bottle = $db->prepare('SELECT BottleID FROM bottles WHERE BottleNumber = ?');
        $bottle->execute([$bottleNumber]);
        $bottleId = $bottle->fetchColumn();
        if ($bottleId) requireRiderScanOwnership($db, (int) $bottleId, 'PICKUP_SCAN', $accId);
        $match = $db->prepare("SELECT odt.DeliveryID, odt.OrderID,
            EXISTS (SELECT 1 FROM pickup p JOIN delivery_pickup_transaction dpt
                ON dpt.PickUpID = p.PickUpID WHERE p.DeliveryID = odt.DeliveryID
                AND dpt.BottleID = odt.BottleID) AS AlreadyPickedUp,
            EXISTS (SELECT 1 FROM bottle_scan_event e WHERE e.ODTID = odt.ODTID
                AND e.EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN', 'PICKUP_SCAN')
                AND e.IsCycleJump = 1) AS ReturnedWithoutPickup
            FROM order_delivery_transaction odt
            JOIN bottles b ON b.BottleID = odt.BottleID
            WHERE b.BottleNumber = ? ORDER BY odt.ODTID DESC LIMIT 1");
        $match->execute([$bottleNumber]);
        $deliveryFilter = ' AND d.DeliveryID = :matchedDeliveryId';
        $matched = $match->fetch(PDO::FETCH_ASSOC);
        $expectedDeliveryId = (int) ($_GET['deliveryId'] ?? 0);
        $expectedOrderId = (int) ($_GET['orderId'] ?? 0);
        // A missing bottle cannot identify its customer. The rider must select
        // the assigned order first; confirmation checks remaining type slots.
        $unregistered = !$bottleId;
        if ($bottleId && !$matched) {
            $tracked = $db->prepare('SELECT 1 FROM unregistered_qrs WHERE BottleID = ?');
            $tracked->execute([(int) $bottleId]);
            $unregistered = (bool) $tracked->fetchColumn();
        }
        if ($unregistered && !$matched && $expectedDeliveryId > 0 && $expectedOrderId > 0) {
            $matched = ['DeliveryID' => $expectedDeliveryId, 'OrderID' => $expectedOrderId,
                'AlreadyPickedUp' => false, 'ReturnedWithoutPickup' => false];
        }
        if (($expectedDeliveryId > 0 && (!$matched || (int) $matched['DeliveryID'] !== $expectedDeliveryId))
            || ($expectedOrderId > 0 && (!$matched || (int) $matched['OrderID'] !== $expectedOrderId))) {
            $selected = $expectedOrderId > 0 ? "Order #$expectedOrderId" : 'the selected order';
            $actual = $matched ? ' It belongs to Order #' . (int) $matched['OrderID'] . '.' : '';
            throw new DomainException("Bottle $bottleNumber does not belong to $selected.$actual");
        }
        $params[':matchedDeliveryId'] = $matched && !$matched['AlreadyPickedUp'] && !$matched['ReturnedWithoutPickup']
            ? (int) $matched['DeliveryID'] : 0;
    }

    /*
     * Get bottles actually delivered for each delivery
     * and bottle type. Undelivered bottles are excluded
     * because they have no order_delivery_transaction row.
     */
    $sql = "
        SELECT
            d.DeliveryID,
            d.OrderID,
            d.AccID,
            d.DeliveryDateTime,
            d.DeliveryStatus,
            o.CustomerID,
            c.CustomerName,
            oi.OrderItemID,
            b.BottleTypeID,
            bt.BottleType,

            COUNT(DISTINCT odt.BottleID) AS DeliveredBottleCount,

            COUNT(
                DISTINCT CASE
                    WHEN dpt.BottleID IS NOT NULL OR returned.ODTID IS NOT NULL
                    THEN odt.BottleID
                END
            ) AS PickedUpBottleCount,

            (
                COUNT(DISTINCT odt.BottleID)
                -
                COUNT(
                    DISTINCT CASE
                        WHEN dpt.BottleID IS NOT NULL OR returned.ODTID IS NOT NULL
                        THEN odt.BottleID
                    END
                )
            ) AS RemainingBottleCount

        FROM delivery d

        INNER JOIN orders o
            ON o.OrderID = d.OrderID

        INNER JOIN customers c
            ON c.CustomerID = o.CustomerID

        INNER JOIN order_delivery_transaction odt
            ON odt.DeliveryID = d.DeliveryID
           AND odt.OrderID = d.OrderID

        INNER JOIN bottles b
            ON b.BottleID = odt.BottleID

        INNER JOIN bottle_types bt
            ON bt.BottleTypeID = b.BottleTypeID

        INNER JOIN accounts a
            ON a.AccID = d.AccID

        LEFT JOIN order_items oi
            ON oi.OrderItemID = odt.OrderItemID
           AND oi.OrderID = odt.OrderID
           AND oi.BottleTypeID = b.BottleTypeID

        LEFT JOIN pickup p
            ON p.DeliveryID = d.DeliveryID
           AND p.AccID = d.AccID

        LEFT JOIN delivery_pickup_transaction dpt
            ON dpt.PickUpID = p.PickUpID
           AND dpt.BottleID = odt.BottleID

        -- A reasoned station scan resolves this delivery's pickup when the
        -- physical pickup scan was omitted. It does not invent a pickup event.
        LEFT JOIN (
            SELECT DISTINCT ODTID FROM bottle_scan_event
            WHERE EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN', 'PICKUP_SCAN')
              AND IsCycleJump = 1
              AND ODTID IS NOT NULL
        ) returned ON returned.ODTID = odt.ODTID

        WHERE d.AccID = :accId
          AND EXISTS
              (SELECT 1 FROM account_roles ar WHERE ar.AccID = a.AccID AND ar.Role = 'RIDER')
          AND d.DeliveryStatus IN ('DELIVERED', 'INCOMPLETE') {$deliveryFilter}

        GROUP BY
            d.DeliveryID,
            d.OrderID,
            d.AccID,
            d.DeliveryDateTime,
            d.DeliveryStatus,
            o.CustomerID,
            c.CustomerName,
            oi.OrderItemID,
            b.BottleTypeID,
            bt.BottleType

        HAVING
            COUNT(DISTINCT odt.BottleID) >
            COUNT(
                DISTINCT CASE
                    WHEN dpt.BottleID IS NOT NULL OR returned.ODTID IS NOT NULL
                    THEN odt.BottleID
                END
            )

        ORDER BY
            d.DeliveryDateTime ASC,
            d.DeliveryID ASC,
            b.BottleTypeID ASC
    ";

    $stmt = $db->prepare($sql);
    $stmt->execute($params);

    $rows = $stmt->fetchAll(PDO::FETCH_ASSOC);

    /*
     * Combine bottle-type rows into one delivery record.
     */
    $deliveries = [];

    foreach ($rows as $row) {
        $deliveryId = (int) $row['DeliveryID'];

        if (!isset($deliveries[$deliveryId])) {
            $deliveries[$deliveryId] = [
                'DeliveryID' => $deliveryId,
                'OrderID' => (int) $row['OrderID'],
                'AccID' => (int) $row['AccID'],
                'DeliveryDateTime' => $row['DeliveryDateTime'],
                'DeliveryStatus' => $row['DeliveryStatus'],
                'CustomerID' => (int) $row['CustomerID'],
                'CustomerName' => $row['CustomerName'],
                'BottleTypes' => [],
                'DeliveredBottleCount' => 0,
                'PickedUpBottleCount' => 0,
                'RemainingBottleCount' => 0
            ];
        }

        $delivered = (int) $row['DeliveredBottleCount'];
        $pickedUp = (int) $row['PickedUpBottleCount'];
        $remaining = (int) $row['RemainingBottleCount'];

        $deliveries[$deliveryId]['BottleTypes'][] = [
            'BottleTypeID' => (int) $row['BottleTypeID'],
            'BottleType' => $row['BottleType'],
            'DeliveredBottleCount' => $delivered,
            'PickedUpBottleCount' => $pickedUp,
            'RemainingBottleCount' => $remaining
        ];

        $deliveries[$deliveryId]['DeliveredBottleCount'] += $delivered;
        $deliveries[$deliveryId]['PickedUpBottleCount'] += $pickedUp;
        $deliveries[$deliveryId]['RemainingBottleCount'] += $remaining;
    }

    echo json_encode([
        'success' => true,
        'data' => array_values($deliveries),
        'matchedBottleNumber' => $bottleNumber !== '' ? $bottleNumber : null
    ]);

} catch (DomainException $e) {
    http_response_code(409);
    echo json_encode(['success' => false, 'message' => $e->getMessage()]);
} catch (PDOException $e) {
    error_log('Pickup orders: ' . $e->getMessage());
    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Unable to retrieve pickup orders.'
    ]);
}
