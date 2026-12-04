import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Plain customer receipt. Signatures are shown in the acknowledgement view.
class OrderReceipt extends StatelessWidget {
  final Map<String, dynamic> receipt;
  const OrderReceipt({super.key, required this.receipt});

  String money(dynamic value) =>
      '\u20b1${NumberFormat('#,##0.00').format(double.tryParse('$value') ?? 0)}';

  Widget row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final order = receipt['order'] as Map;
    final items = receipt['items'] as List? ?? [];
    final deliveryFee =
        double.tryParse('${receipt['deliveryFee'] ?? order['DeliveryFee']}') ??
        0;
    final subtotal =
        double.tryParse('${receipt['bottleSubtotal']}') ??
        ((double.tryParse('${receipt['total']}') ?? 0) - deliveryFee);
    final date = DateTime.tryParse('${order['OrderDateTime']}');
    final deliveryDate = DateTime.tryParse('${order['DeliveryDateTime']}');
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 356),
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.black,
              fontSize: 12,
              height: 1.5,
              fontFamily: 'monospace',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ALWAYS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    letterSpacing: 2,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Bottle delivery & pickup',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  'DELIVERY RECEIPT',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  '${receipt['receiptNumber']}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 18),
                const _ReceiptRule(),
                const SizedBox(height: 16),
                row('Order', '#${order['OrderID']}'),
                row(
                  'Date',
                  date == null
                      ? ''
                      : DateFormat('MMM dd, yyyy hh:mm a').format(date),
                ),
                row(
                  'Delivery date & time',
                  deliveryDate == null
                      ? '-'
                      : DateFormat('MMM dd, yyyy hh:mm a').format(deliveryDate),
                ),
                row(
                  'Payment status',
                  '${order['PaymentStatus'] ?? '-'}'.replaceAll('_', ' '),
                ),
                row('Customer', '${order['CustomerName']}'),
                row(
                  'Address',
                  '${order['CustomerAddress'] ?? ''}'.trim().isEmpty
                      ? 'No address provided'
                      : '${order['CustomerAddress']}',
                ),
                row(
                  'Delivered by',
                  '${order['RiderName'] ?? ''}'.trim().isEmpty
                      ? 'Not assigned'
                      : '${order['RiderName']}',
                ),
                const SizedBox(height: 16),
                const _ReceiptRule(),
                const SizedBox(height: 12),
                DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 10),
                  child: row('ITEM', 'AMOUNT'),
                ),
                const SizedBox(height: 14),
                for (final item in items) ...[
                  row(
                    '${item['BottleType'] ?? 'Bottle'}',
                    money(item['LineTotal']),
                    bold: true,
                  ),
                  const SizedBox(height: 2),
                  row(
                    'Qty × price',
                    '${item['Quantity']} × ${money(item['UnitPrice'])}',
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 12),
                row('Total bottles', '${receipt['quantity']}'),
                const SizedBox(height: 12),
                const _ReceiptRule(),
                const SizedBox(height: 16),
                row('Bottle subtotal', money(subtotal)),
                row('Delivery fee', money(deliveryFee)),
                row('Order total', money(receipt['total'])),
                row('Billable amount', money(receipt['billableAmount'])),
                row('Amount paid', money(receipt['paidAmount'])),
                const SizedBox(height: 12),
                const _ReceiptRule(),
                const SizedBox(height: 12),
                DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 14),
                  child: row(
                    'BALANCE DUE',
                    money(receipt['outstandingAmount']),
                    bold: true,
                  ),
                ),
                const SizedBox(height: 16),
                const _ReceiptRule(),
                const SizedBox(height: 18),
                const Text(
                  'Thank you for choosing Always.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11),
                ),
                const SizedBox(height: 4),
                const Text(
                  'System-generated receipt',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptRule extends StatelessWidget {
  const _ReceiptRule();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 1, child: CustomPaint(painter: _ReceiptRulePainter()));
}

class _ReceiptRulePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.black
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, .5),
        Offset((x + 3).clamp(0, size.width), .5),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptRulePainter oldDelegate) => false;
}
