<?php

header('Content-Type: application/json');

require_once '../../config/database.php';
require_once __DIR__ . '/../../services/bottle_condition.php';
require_once __DIR__ . '/../../services/bottle_cycle.php';

$db = null;

try {

    $database = new Database();
    $db = $database->connect();

    $input = json_decode(
        file_get_contents('php://input'),
        true
    );

    $accId = isset($input['accId'])
        ? (int) $input['accId']
        : 0;

    $orderId = isset($input['orderId'])
        ? (int) $input['orderId']
        : 0;

    $deliveryId = isset($input['deliveryId'])
        ? (int) $input['deliveryId']
        : 0;

    $bottleNumber = isset($input['bottleNumber'])
        ? trim($input['bottleNumber'])
        : '';

    /*
     * GPS LOCATION
     *
     * Flutter will send these values when the bottle is scanned.
     *
     * They are optional for now so the PHP endpoint can still
     * be tested before the Flutter GPS update is made.
     */

    $latitude = isset($input['latitude'])
        ? (float) $input['latitude']
        : null;

    $longitude = isset($input['longitude'])
        ? (float) $input['longitude']
        : null;

    $locationAccuracy = isset($input['accuracy'])
        ? (float) $input['accuracy']
        : null;

    if (
        $accId <= 0 ||
        $orderId <= 0 ||
        $deliveryId <= 0 ||
        $bottleNumber === ''
    ) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' => 'Invalid pickup information.'
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 1. VERIFY DELIVERED DELIVERY BELONGS TO THIS RIDER
     * ---------------------------------------------------------
     */

    $deliverySql = "
        SELECT
            d.DeliveryID,
            d.OrderID,
            d.AccID,
            d.DeliveryStatus,

            o.Quantity,
            o.CustomerID,
            c.CustomerName,
            o.BottleTypeID,

            bt.BottleType

        FROM delivery d

        INNER JOIN orders o
            ON d.OrderID = o.OrderID

        INNER JOIN customers c
            ON o.CustomerID = c.CustomerID

        INNER JOIN bottle_types bt
            ON o.BottleTypeID = bt.BottleTypeID

        INNER JOIN accounts a
            ON d.AccID = a.AccID

        WHERE d.DeliveryID = :deliveryId
          AND d.OrderID = :orderId
          AND d.AccID = :accId
          AND EXISTS
              (SELECT 1 FROM account_roles ar WHERE ar.AccID = a.AccID AND ar.Role = 'RIDER')

        LIMIT 1
    ";

    $deliveryStmt = $db->prepare($deliverySql);

    $deliveryStmt->execute([
        ':deliveryId' => $deliveryId,
        ':orderId' => $orderId,
        ':accId' => $accId
    ]);

    $delivery = $deliveryStmt->fetch();

    if (!$delivery) {

        http_response_code(404);

        echo json_encode([
            'success' => false,
            'message' =>
                'Delivery not found or not assigned to this rider.'
        ]);

        exit;
    }

    /*
     * Pickup is only allowed after the delivery has been
     * completed.
     */

    if ($delivery['DeliveryStatus'] !== 'DELIVERED') {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' =>
                'This bottle cannot be picked up because the delivery has not been completed.'
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 2. FIND PHYSICAL BOTTLE
     * ---------------------------------------------------------
     */

    $db->beginTransaction();
    saveUnregisteredQr($db, $bottleNumber, $accId,
        (int) ($input['bottleTypeId'] ?? $delivery['BottleTypeID']));

    $bottleSql = "
        SELECT
            b.BottleID,
            b.BottleNumber,
            b.BottleTypeID,
            bt.BottleType

        FROM bottles b

        INNER JOIN bottle_types bt
            ON b.BottleTypeID = bt.BottleTypeID

        WHERE b.BottleNumber = :bottleNumber

        LIMIT 1
    ";

    $bottleStmt = $db->prepare($bottleSql);

    $bottleStmt->execute([
        ':bottleNumber' => $bottleNumber
    ]);

    $bottle = $bottleStmt->fetch();

    if (!$bottle) {

        http_response_code(404);

        echo json_encode([
            'success' => false,
            'message' => 'Bottle not found.'
        ]);

        exit;
    }

    $bottleId = (int) $bottle['BottleID'];
    requireHealthyBottle($db, $bottleId, true);

    /*
     * ---------------------------------------------------------
     * 3. VERIFY BOTTLE TYPE
     * ---------------------------------------------------------
     */

    if (
        (int) $bottle['BottleTypeID'] !==
        (int) $delivery['BottleTypeID']
    ) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' =>
                'This bottle type does not match the delivered order.'
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 4. VERIFY THIS EXACT BOTTLE WAS DELIVERED
     *    FOR THIS ORDER AND DELIVERY
     * ---------------------------------------------------------
     */

    $deliveredSql = "
        SELECT
            odt.ODTID,
            odt.OrderID,
            odt.DeliveryID,
            odt.BottleID

        FROM order_delivery_transaction odt

        INNER JOIN delivery d
            ON odt.DeliveryID = d.DeliveryID

        WHERE odt.BottleID = :bottleId
          AND odt.OrderID = :orderId
          AND odt.DeliveryID = :deliveryId
          AND d.DeliveryStatus = 'DELIVERED'

        LIMIT 1
    ";

    $deliveredStmt = $db->prepare($deliveredSql);

    $deliveredStmt->execute([
        ':bottleId' => $bottleId,
        ':orderId' => $orderId,
        ':deliveryId' => $deliveryId
    ]);

    $delivered = $deliveredStmt->fetch();
    if (!$delivered) {
        $delivered = unregisteredPickupSlot($db, $bottleId, $orderId, $deliveryId);
    }

    if (!$delivered) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' =>
                'This bottle does not belong to the selected order. It was not recorded as delivered for this order.'
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 5. CHECK IF THIS BOTTLE WAS ALREADY PICKED UP
     *    FOR THIS DELIVERY
     * ---------------------------------------------------------
     */

    $alreadyPickedSql = "
        SELECT
            dpt.DPTID

        FROM delivery_pickup_transaction dpt

        INNER JOIN pickup p
            ON dpt.PickUpID = p.PickUpID

        WHERE dpt.BottleID = :bottleId
          AND p.DeliveryID = :deliveryId
          AND p.AccID = :accId

        LIMIT 1
    ";

    $alreadyPickedStmt = $db->prepare(
        $alreadyPickedSql
    );

    $alreadyPickedStmt->execute([
        ':bottleId' => $bottleId,
        ':deliveryId' => $deliveryId,
        ':accId' => $accId
    ]);

    if ($alreadyPickedStmt->fetch()) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' =>
                'This bottle has already been picked up for this delivery.'
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 6. COUNT ALL BOTTLES ALREADY PICKED UP
     * ---------------------------------------------------------
     */

    $currentCountSql = "
        SELECT
            COUNT(DISTINCT odt.BottleID) AS PickedUpCount

        FROM order_delivery_transaction odt
        LEFT JOIN pickup p ON p.DeliveryID = odt.DeliveryID AND p.AccID = :accId
        LEFT JOIN delivery_pickup_transaction dpt
            ON dpt.PickUpID = p.PickUpID AND dpt.BottleID = odt.BottleID
        LEFT JOIN (
            SELECT DISTINCT ODTID FROM bottle_scan_event
            WHERE EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN', 'PICKUP_SCAN')
              AND IsCycleJump = 1 AND ODTID IS NOT NULL
        ) returned ON returned.ODTID = odt.ODTID
        WHERE odt.DeliveryID = :deliveryId
          AND (dpt.BottleID IS NOT NULL OR returned.ODTID IS NOT NULL)
    ";

    $currentCountStmt = $db->prepare(
        $currentCountSql
    );

    $currentCountStmt->execute([
        ':deliveryId' => $deliveryId,
        ':accId' => $accId
    ]);

    $currentCount = $currentCountStmt->fetch();

    $pickedUpCount = (int) $currentCount['PickedUpCount'];

    $requiredCount = (int) $delivery['Quantity'];

    $remainingBeforePickup =
        $requiredCount - $pickedUpCount;

    if ($remainingBeforePickup <= 0) {

        http_response_code(400);

        echo json_encode([
            'success' => false,
            'message' =>
                'All required bottles have already been picked up.',

            'data' => [
                'pickedUpQuantity' => $pickedUpCount,
                'requiredQuantity' => $requiredCount,
                'remainingQuantity' => 0
            ]
        ]);

        exit;
    }

    /*
     * ---------------------------------------------------------
     * 7. CREATE OR GET PICKUP SESSION
     * ---------------------------------------------------------
     *
     * We continue to reuse the existing pickup session.
     *
     * The individual scan time/location is now stored separately
     * in bottle_scan_event.
     */

    $pickupSql = "
        SELECT
            PickUpID

        FROM pickup

        WHERE DeliveryID = :deliveryId
          AND AccID = :accId

        ORDER BY PickUpID ASC

        LIMIT 1
    ";

    $pickupStmt = $db->prepare($pickupSql);

    $pickupStmt->execute([
        ':deliveryId' => $deliveryId,
        ':accId' => $accId
    ]);

    $pickup = $pickupStmt->fetch();

    /*
     * ---------------------------------------------------------
     * 8. START DATABASE TRANSACTION
     * ---------------------------------------------------------
     */

    if (!$db->inTransaction()) $db->beginTransaction();

    try {
        requireHealthyBottle($db, $bottleId, true);
        $db->prepare('SELECT BottleID FROM bottles WHERE BottleID = ? FOR UPDATE')->execute([$bottleId]);
        $returnedStmt = $db->prepare("SELECT 1 FROM bottle_scan_event WHERE ODTID = ?
            AND EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN', 'PICKUP_SCAN')
            AND IsCycleJump = 1 LIMIT 1");
        $returnedStmt->execute([(int) $delivered['ODTID']]);
        if ($returnedStmt->fetchColumn()) {
            throw new DomainException('This bottle has already returned to the station for this delivery.');
        }
        requireRiderScanOwnership($db, $bottleId, 'PICKUP_SCAN', $accId);
        $transition = requireScanTransition($db, $bottleId, 'PICKUP_SCAN',
            $input['jumpReason'] ?? null,
            array_key_exists('previousScanEventId', $input) ? ($input['previousScanEventId'] ?? 0) : null);

        /*
         * Create pickup session if one does not already exist.
         */

        if ($pickup) {

            $pickUpId = (int) $pickup['PickUpID'];

        } else {

            $insertPickupSql = "
                INSERT INTO pickup
                (
                    DeliveryID,
                    AccID,
                    PickUpDateTime
                )
                VALUES
                (
                    :deliveryId,
                    :accId,
                    CURRENT_TIMESTAMP
                )
            ";

            $insertPickupStmt = $db->prepare(
                $insertPickupSql
            );

            $insertPickupStmt->execute([
                ':deliveryId' => $deliveryId,
                ':accId' => $accId
            ]);

            $pickUpId = (int) $db->lastInsertId();
        }

        /*
         * -----------------------------------------------------
         * 9. INSERT PICKUP TRANSACTION
         * -----------------------------------------------------
         */

        $insertTransactionSql = "
            INSERT INTO delivery_pickup_transaction
            (
                PickUpID,
                BottleID
            )
            VALUES
            (
                :pickUpId,
                :bottleId
            )
        ";

        $insertTransactionStmt = $db->prepare(
            $insertTransactionSql
        );

        $insertTransactionStmt->execute([
            ':pickUpId' => $pickUpId,
            ':bottleId' => $bottleId
        ]);

        $dptId = (int) $db->lastInsertId();
        setBottleCycle($db, $bottleId, 'COLLECTED', $accId, null, (int) $delivered['ODTID'], $dptId);

        /*
         * -----------------------------------------------------
         * 10. RECORD PHYSICAL PICKUP SCAN
         * -----------------------------------------------------
         *
         * This is the permanent audit record.
         *
         * ScanDateTime comes from MariaDB server time.
         */

        $scanEventSql = "
            INSERT INTO bottle_scan_event
            (
                BottleID,
                AccID,
                EventType,
                IsCycleJump,
                PreviousScanEventID,
                ExpectedPreviousEventType,
                JumpReason,
                OrderID,
                DeliveryID,
                PickUpID,
                DPTID,
                ODTID,
                ScanDateTime,
                Latitude,
                Longitude,
                LocationAccuracy
            )
            VALUES
            (
                :bottleId,
                :accId,
                'PICKUP_SCAN',
                :isCycleJump,
                :previousScanEventId,
                :expectedPreviousEventType,
                :jumpReason,
                :orderId,
                :deliveryId,
                :pickUpId,
                :dptId,
                :odtId,
                CURRENT_TIMESTAMP,
                :latitude,
                :longitude,
                :locationAccuracy
            )
        ";

        $scanEventStmt = $db->prepare(
            $scanEventSql
        );

        $scanEventStmt->execute([
            ':bottleId' => $bottleId,
            ':accId' => $accId,
            ':isCycleJump' => (int) $transition['isCycleJump'],
            ':previousScanEventId' => $transition['previousScanEventId'],
            ':expectedPreviousEventType' => $transition['expectedPreviousEventType'],
            ':jumpReason' => $transition['jumpReason'],
            ':orderId' => $orderId,
            ':deliveryId' => $deliveryId,
            ':pickUpId' => $pickUpId,
            ':dptId' => $dptId,
            ':odtId' => (int) $delivered['ODTID'],
            ':latitude' => $latitude,
            ':longitude' => $longitude,
            ':locationAccuracy' => $locationAccuracy
        ]);

        $scanEventId = (int) $db->lastInsertId();

        /*
         * -----------------------------------------------------
         * 11. UPDATE PICKUP ACTIVITY TIMESTAMP
         * -----------------------------------------------------
         *
         * This is still useful as the overall pickup session
         * timestamp.
         *
         * The exact time of each bottle scan is preserved in
         * bottle_scan_event.
         */

        $updatePickupSql = "
            UPDATE pickup

            SET PickUpDateTime = CURRENT_TIMESTAMP

            WHERE PickUpID = :pickUpId
              AND DeliveryID = :deliveryId
              AND AccID = :accId
        ";

        $updatePickupStmt = $db->prepare(
            $updatePickupSql
        );

        $updatePickupStmt->execute([
            ':pickUpId' => $pickUpId,
            ':deliveryId' => $deliveryId,
            ':accId' => $accId
        ]);

        /*
         * Everything succeeded.
         */

        $db->commit();

    } catch (PDOException $e) {

        if ($db->inTransaction()) {
            $db->rollBack();
        }

        throw $e;
    }

    /*
     * ---------------------------------------------------------
     * 12. COUNT TOTAL PICKED UP BOTTLES
     * ---------------------------------------------------------
     */

    $countSql = "
        SELECT
            COUNT(DISTINCT odt.BottleID) AS PickedUpCount

        FROM order_delivery_transaction odt
        LEFT JOIN pickup p ON p.DeliveryID = odt.DeliveryID AND p.AccID = :accId
        LEFT JOIN delivery_pickup_transaction dpt
            ON dpt.PickUpID = p.PickUpID AND dpt.BottleID = odt.BottleID
        LEFT JOIN (
            SELECT DISTINCT ODTID FROM bottle_scan_event
            WHERE EventType IN ('UNLOAD_SCAN', 'REFILL_SCAN', 'LOAD_SCAN', 'PICKUP_SCAN')
              AND IsCycleJump = 1 AND ODTID IS NOT NULL
        ) returned ON returned.ODTID = odt.ODTID
        WHERE odt.DeliveryID = :deliveryId
          AND (dpt.BottleID IS NOT NULL OR returned.ODTID IS NOT NULL)
    ";

    $countStmt = $db->prepare($countSql);

    $countStmt->execute([
        ':deliveryId' => $deliveryId,
        ':accId' => $accId
    ]);

    $count = $countStmt->fetch();

    $pickedUpCount = (int) $count['PickedUpCount'];

    $remainingQuantity =
        $requiredCount - $pickedUpCount;

    /*
     * ---------------------------------------------------------
     * 13. SUCCESS RESPONSE
     * ---------------------------------------------------------
     */

    echo json_encode([
        'success' => true,

        'message' =>
            $remainingQuantity > 0
                ? 'Bottle pickup recorded successfully. Some bottles remain to be picked up.'
                : 'Bottle pickup recorded successfully. All bottles have now been picked up.',

        'data' => [
            'pickUpId' => $pickUpId,
            'dptId' => $dptId,
            'scanEventId' => $scanEventId,

            'bottleId' => $bottleId,
            'bottleNumber' => $bottle['BottleNumber'],
            'bottleType' => $bottle['BottleType'],

            'pickedUpQuantity' => $pickedUpCount,
            'requiredQuantity' => $requiredCount,
            'remainingQuantity' => $remainingQuantity
        ]
    ]);

} catch (DomainException $e) {
    if ($db !== null && $db->inTransaction()) {
        $db->rollBack();
    }
    http_response_code(409);
    echo json_encode(['success' => false, 'message' => $e->getMessage()]);
} catch (PDOException $e) {

    if ($db !== null && $db->inTransaction()) {
        $db->rollBack();
    }

    http_response_code(500);

    echo json_encode([
        'success' => false,
        'message' => 'Database error.'
    ]);
}
