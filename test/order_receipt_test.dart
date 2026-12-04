import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/widgets/order_receipt.dart';

void main() {
  testWidgets('receipt is plain, names rider, and omits payment list', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrderReceipt(
              receipt: {
                'receiptNumber': 'ALW-00045',
                'order': {
                  'OrderID': 45,
                  'OrderDateTime': '2026-11-06 10:00:00',
                  'CustomerName': 'Maria',
                  'CustomerAddress': 'Sample address',
                  'RiderName': 'Juan Cruz',
                },
                'items': [
                  {
                    'BottleType': 'Slim',
                    'Quantity': 4,
                    'UnitPrice': 35,
                    'LineTotal': 140,
                  },
                ],
                'quantity': 4,
                'bottleSubtotal': 140,
                'deliveryFee': 25,
                'total': 165,
                'billableAmount': 140,
                'paidAmount': 140,
                'outstandingAmount': 0,
                'payments': [
                  {'PaymentID': 2, 'PaymentType': 'CASH', 'Amount': 140},
                ],
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('ALW-00045'), findsOneWidget);
    expect(find.text('Delivered by'), findsOneWidget);
    expect(find.text('Juan Cruz'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('Payments'), findsNothing);
    expect(find.text('CASH'), findsNothing);
    expect(find.text('Bottle subtotal'), findsOneWidget);
    expect(find.text('Delivery fee'), findsOneWidget);
    expect(find.text('\u20b125.00'), findsOneWidget);
    expect(find.text('\u20b1165.00'), findsOneWidget);
  });
}
