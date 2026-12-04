<?php
function systemReceiptNumber(int $id): string
{
    return 'ALW-' . str_pad((string) $id, 5, '0', STR_PAD_LEFT);
}
function systemReceipt(PDO $db, int $id): array
{
    $q = $db->prepare(
        'SELECT o.OrderID,o.OrderDateTime,o.OrderStatus,o.PaymentStatus,c.CustomerName,c.CustomerAddress FROM orders o JOIN customers c ON c.CustomerID=o.CustomerID WHERE o.OrderID=?'
    );
    $q->execute([$id]);
    $order = $q->fetch(PDO::FETCH_ASSOC);
    if (!$order) {
        throw new InvalidArgumentException('Order not found.');
    }
    $riderQuery = $db->prepare(
        "SELECT a.AccName, d.DeliveryStatus, d.DeliveryDateTime FROM delivery d LEFT JOIN accounts a ON a.AccID = d.AccID
         WHERE d.OrderID = ? AND d.DeliveryStatus NOT IN ('CANCELLED', 'DELETED')
         ORDER BY d.DeliveryID DESC LIMIT 1"
    );
    $riderQuery->execute([$id]);
    $delivery = $riderQuery->fetch(PDO::FETCH_ASSOC);
    $order['RiderName'] = $delivery['AccName'] ?? null;
    $order['DeliveryDateTime'] = $delivery && $delivery['DeliveryStatus'] === 'DELIVERED'
        ? $delivery['DeliveryDateTime'] : null;
    $q = $db->prepare(
        'SELECT bt.BottleType,oi.Quantity,oi.UnitPrice,COALESCE(oi.LineTotal,oi.Quantity*oi.UnitPrice) LineTotal FROM order_items oi JOIN bottle_types bt ON bt.BottleTypeID=oi.BottleTypeID WHERE oi.OrderID=? ORDER BY oi.OrderItemID'
    );
    $q->execute([$id]);
    $items = $q->fetchAll(PDO::FETCH_ASSOC);
    if (!$items) {
        $q = $db->prepare(
            'SELECT bt.BottleType,o.Quantity,o.UnitPrice,o.Quantity*o.UnitPrice LineTotal FROM orders o LEFT JOIN bottle_types bt ON bt.BottleTypeID=o.BottleTypeID WHERE o.OrderID=?'
        );
        $q->execute([$id]);
        $items = $q->fetchAll(PDO::FETCH_ASSOC);
    }
    $q = $db->prepare(
        'SELECT p.PaymentID,p.PaymentType,p.ReferenceNumber,opt.Amount FROM order_payment_transaction opt JOIN payments p ON p.PaymentID=opt.PaymentID WHERE opt.OrderID=? ORDER BY p.PaymentID'
    );
    $q->execute([$id]);
    $payments = $q->fetchAll(PDO::FETCH_ASSOC);
    $paid = array_sum(
        array_map(
            static fn($p) => $p['PaymentType'] === 'FREE' ? 0 : (float) $p['Amount'],
            $payments
        )
    );
    $q = $db->prepare('SELECT ' . billableAmountSql('o') . ' FROM orders o WHERE o.OrderID=?');
    $q->execute([$id]);
    $billable = round((float) $q->fetchColumn(), 2);
    return [
        'receiptNumber' => systemReceiptNumber($id),
        'order' => $order,
        'items' => $items,
        'quantity' => array_sum(array_column($items, 'Quantity')),
        'total' => round(array_sum(array_column($items, 'LineTotal')), 2),
        'billableAmount' => $billable,
        'paidAmount' => round($paid, 2),
        'outstandingAmount' => max(0, round($billable - $paid, 2)),
        'payments' => $payments
    ];
}
function bottleAcknowledgementStatement(
    string $receiver,
    string $rider,
    string $kind,
    int $count
): string {
    $bottles = $count === 1 ? 'bottle' : 'bottles';
    return $kind === 'PICKUP'
        ? "I acknowledge that the rider picked up {$count} {$bottles} from me."
        : "I acknowledge receiving {$count} {$bottles} from the rider.";
}

function validateBottleAcknowledgement(mixed $value): array
{
    if (!is_array($value)) {
        throw new InvalidArgumentException('Receiver name and signature are required.');
    }
    if (($value['skipped'] ?? false) === true) {
        return ['skipped' => true, 'receiverName' => '', 'signature' => []];
    }
    $name = trim((string) ($value['receiverName'] ?? ''));
    $strokes = $value['signature'] ?? null;
    if ($name === '' || strlen($name) > 200 || !is_array($strokes) || count($strokes) > 200) {
        throw new InvalidArgumentException('Invalid receiver name or signature.');
    }
    $count = 0;
    $distance = 0;
    foreach ($strokes as $stroke) {
        if (!is_array($stroke) || count($stroke) < 2) {
            throw new InvalidArgumentException('Please draw a signature.');
        }
        $previous = null;
        foreach ($stroke as $p) {
            if (
                ++$count > 12000 ||
                !is_array($p) ||
                count($p) !== 2 ||
                !is_numeric($p[0]) ||
                !is_numeric($p[1]) ||
                !is_finite((float) $p[0]) ||
                !is_finite((float) $p[1]) ||
                $p[0] < 0 ||
                $p[0] > 1 ||
                $p[1] < 0 ||
                $p[1] > 1
            ) {
                throw new InvalidArgumentException('Invalid signature points.');
            }
            if ($previous) {
                $distance += abs($p[0] - $previous[0]) + abs($p[1] - $previous[1]);
            }
            $previous = $p;
        }
    }
    if ($count < 3 || $distance < 0.02) {
        throw new InvalidArgumentException('Please draw a signature.');
    }
    return ['receiverName' => $name, 'signature' => $strokes];
}
function saveBottleAcknowledgement(
    PDO $db,
    array $ack,
    string $kind,
    int $actor,
    int $orderId,
    int $deliveryId,
    array $bottles
): int {
    if (!$db->inTransaction()) {
        throw new LogicException('Acknowledgement requires a transaction.');
    }
    $ack = validateBottleAcknowledgement($ack);
    if (!in_array($kind, ['DELIVERY', 'PICKUP'], true) || !$bottles) {
        throw new InvalidArgumentException('Invalid acknowledgement batch.');
    }
    $riderQuery = $db->prepare('SELECT AccName FROM accounts WHERE AccID = ?');
    $riderQuery->execute([$actor]);
    $riderName = $riderQuery->fetchColumn();
    if (!$riderName) {
        throw new InvalidArgumentException('Rider account not found.');
    }
    $statement = bottleAcknowledgementStatement(
        $ack['receiverName'],
        $riderName,
        $kind,
        count($bottles)
    );
    if (($ack['skipped'] ?? false) === true) {
        $statement = 'Acknowledgement skipped by rider; no receiver signature collected.';
    }
    $q = $db->prepare(
        'INSERT INTO bottle_acknowledgements (OrderID,DeliveryID,AccID,Kind,ReceiverName,BottleCount,Statement,SignatureJson,BottlesJson,ReceiptJson) VALUES (?,?,?,?,?,?,?,?,?,?)'
    );
    $q->execute([
        $orderId ?: null,
        $deliveryId ?: null,
        $actor,
        $kind,
        $ack['receiverName'],
        count($bottles),
        $statement,
        json_encode($ack['signature'], JSON_THROW_ON_ERROR),
        json_encode($bottles, JSON_THROW_ON_ERROR),
        $orderId ? json_encode(systemReceipt($db, $orderId), JSON_THROW_ON_ERROR) : null
    ]);
    return (int) $db->lastInsertId();
}
