import 'dart:io';

import 'package:syawla/models/order_details.dart';
import 'package:syawla/screens/rider/payment_screen.dart';
import 'package:syawla/screens/rider/receipt_acknowledgement_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/screens/rider/account_delivery_review_screen.dart';
import 'package:syawla/services/rider_service.dart';

Map<String, dynamic> allocation(
  int id,
  int count,
  List<Map<String, dynamic>> items,
) => {
  'order': {
    'OrderID': id,
    'CustomerID': 1,
    'CustomerName': 'Customer',
    'OrderDateTime': '2026-01-0$id 08:00:00',
    'OrderStatus': 'PENDING',
    'PaymentStatus': 'UNPAID',
    'DeliveryID': id,
    'DeliveryDateTime': '2026-01-0$id 08:00:00',
    'DeliveryStatus': 'ASSIGNED',
    'DeliveryFee': 25,
    'TotalAmount': 200,
    'TotalQuantity': 5,
    'RemainingQuantity': 5,
    'items': items,
  },
  'bottles': List.generate(
    count,
    (i) => {'bottleNumber': '$id-$i', 'bottleTypeId': 1},
  ),
  'collectableAmount': count * 35 + 25,
};
Map<String, dynamic> item(int id, String name, int count) => {
  'OrderItemID': id,
  'BottleTypeID': id,
  'BottleType': name,
  'Quantity': count,
  'UnitPrice': 35,
  'ItemTotal': count * 35,
};

class CheckoutService extends RiderService {
  final payments = <int, double>{};
  Map<String, dynamic>? acknowledgements;
  int deliveries = 0;
  bool failPayment = false;
  @override
  Future<Map<String, dynamic>> getReceipt({
    required int accId,
    required int orderId,
  }) async => {
    'receiptNumber': 'ALW-0000$orderId',
    'order': {
      ...allocation(orderId, 5, [item(1, 'Round', 5)])['order'],
      'DeliveryDateTime': '2026-11-13 14:35:00',
      'PaymentStatus': (payments[orderId] ?? 0) >= 200 ? 'PAID' : 'UNPAID',
    },
    'items': [],
    'quantity': 5,
    'total': 200,
    'billableAmount': 200,
    'paidAmount': payments[orderId] ?? 0,
    'outstandingAmount': 200 - (payments[orderId] ?? 0),
  };
  @override
  Future<OrderDetails> getOrderDetails({
    required int orderId,
    required int accId,
  }) async => OrderDetails.fromJson({
    ...allocation(orderId, 5, [item(1, 'Round', 5)])['order'],
    'OutstandingAmount': 200 - (payments[orderId] ?? 0),
  });
  @override
  Future<Map<String, dynamic>> accountDelivery({
    required int accId,
    required int customerId,
    required List<Map<String, dynamic>> bottles,
    String action = 'preview',
    String? snapshot,
    Map<String, dynamic>? acknowledgements,
    Map<String, String>? incompleteReasons,
  }) async {
    deliveries++;
    this.acknowledgements = acknowledgements;
    return {};
  }

  @override
  Future<Map<String, dynamic>> createPayment({
    required int accId,
    required int orderId,
    required double paymentAmount,
    required String paymentType,
    File? receiptImage,
    String? notes,
  }) async {
    if (failPayment && orderId == 2) throw Exception('Payment unavailable');
    payments[orderId] = paymentAmount;
    return {};
  }
}

void main() {
  Future<void> openCheckout(
    WidgetTester tester,
    CheckoutService service,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountDeliveryReviewScreen(
          account: Account(
            accId: 1,
            accName: 'Rider',
            accEmail: '',
            accUsername: 'rider',
            accType: 'RIDER',
          ),
          customerId: 1,
          bottles: const [],
          riderService: service,
          preview: {
            'snapshot': 'test',
            'allocations': [
              allocation(2, 5, [item(1, 'Round', 5)]),
              allocation(1, 5, [item(1, 'Round', 5)]),
            ],
          },
        ),
      ),
    );
    await tester.tap(find.text('Continue to payment'));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  for (final amount in [0, 250, 400]) {
    testWidgets(
      'two orders use one checkout with amount $amount and skipped acknowledgement',
      (tester) async {
        final service = CheckoutService();
        await openCheckout(tester, service);
        expect(find.byType(PaymentScreen), findsOneWidget);
        expect(find.text('\u20B1400.00'), findsOneWidget);
        if (amount == 0) {
          await tapVisible(tester, 'Continue without payment');
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
        } else {
          await tester.enterText(find.byType(TextField).first, '$amount');
          await tester.pump();
          expect(
            find.textContaining(
              'Order #1: due \u20B1200.00 · payment \u20B1200.00',
            ),
            findsOneWidget,
          );
          await tapVisible(tester, 'Continue to acknowledgement');
        }
        expect(find.byType(ReceiptAcknowledgementScreen), findsOneWidget);
        expect(
          find.text('I acknowledge receiving 10 bottles from the rider.'),
          findsOneWidget,
        );
        expect(find.text('Order #1 · 5 bottles'), findsOneWidget);
        await tapVisible(tester, 'Skip acknowledgement');
        expect(service.deliveries, 1);
        expect(service.acknowledgements, {
          '1': {'skipped': true},
          '2': {'skipped': true},
        });
        expect(
          service.payments,
          amount == 0 ? {} : {1: 200.0, 2: (amount - 200).toDouble()},
        );
        expect(find.text('Delivery complete'), findsOneWidget);
        await tapVisible(tester, 'Delivery details');
        expect(find.textContaining('Acknowledgement skipped.'), findsOneWidget);
        expect(find.byType(PaymentScreen), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('back from acknowledgement preserves payment without saving', (
    tester,
  ) async {
    final service = CheckoutService();
    await openCheckout(tester, service);
    await tester.enterText(find.byType(TextField).first, '250');
    await tester.enterText(find.byType(TextField).at(1), 'Customer paid cash');
    await tapVisible(tester, 'Continue to acknowledgement');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(service.deliveries, 0);
    expect(service.payments, isEmpty);
    expect(find.byType(PaymentScreen), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '250',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      'Customer paid cash',
    );
    await tapVisible(tester, 'Continue to acknowledgement');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PaymentScreen), findsOneWidget);
    expect(service.deliveries, 0);
    await tapVisible(tester, 'Continue to acknowledgement');
    await tapVisible(tester, 'Skip acknowledgement');
    expect(service.deliveries, 1);
    expect(service.payments, {1: 200.0, 2: 50.0});
  });
  testWidgets('one receiver signature is shared across both orders', (
    tester,
  ) async {
    final service = CheckoutService();
    await openCheckout(tester, service);
    await tester.enterText(find.byType(TextField).first, '250');
    await tapVisible(tester, 'Continue to acknowledgement');
    await tester.scrollUntilVisible(
      find.byType(TextField),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), 'Test receiver');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Add signature');
    final canvas = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_SignaturePainter',
    );
    final origin = tester.getCenter(canvas);
    final gesture = await tester.startGesture(origin);
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(origin + Offset(i * 5, i * 2));
      await tester.pump();
    }
    await gesture.up();
    await tapVisible(tester, 'Done signing');
    await tapVisible(tester, 'Use signed acknowledgement');
    expect(service.deliveries, 1);
    expect(service.acknowledgements!['1'], service.acknowledgements!['2']);
    expect(service.acknowledgements!['1']['receiverName'], 'Test receiver');
    expect(service.acknowledgements!['1']['signature'], isNotEmpty);
    await tapVisible(tester, 'Delivery details');
    expect(find.textContaining('Acknowledgement signed.'), findsOneWidget);
  });
  testWidgets(
    'payment failure is reported together with saved delivery results',
    (tester) async {
      final service = CheckoutService()..failPayment = true;
      await openCheckout(tester, service);
      await tester.enterText(find.byType(TextField).first, '250');
      await tapVisible(tester, 'Continue to acknowledgement');
      await tapVisible(tester, 'Skip acknowledgement');
      expect(service.deliveries, 1);
      expect(service.payments, {1: 200.0});
      await tapVisible(tester, 'Delivery details');
      expect(
        find.textContaining('Payment needs attention: Payment unavailable'),
        findsOneWidget,
      );
      expect(find.byType(PaymentScreen), findsNothing);
    },
  );

  testWidgets(
    'review shows both partially delivered orders and requires a reason',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AccountDeliveryReviewScreen(
            account: Account(
              accId: 1,
              accName: 'Rider',
              accEmail: '',
              accUsername: 'rider',
              accType: 'RIDER',
            ),
            customerId: 1,
            bottles: const [],
            riderService: RiderService(),
            preview: {
              'snapshot': 'test',
              'allocations': [
                allocation(1, 3, [item(1, 'Round', 3), item(2, 'Slim', 2)]),
                allocation(2, 2, [item(1, 'Round', 5)]),
              ],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Order #1'), 150);
      expect(find.text('Order #1'), findsOneWidget);
      expect(
        find.text('Round: 0 delivered before, 3 this visit'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Order #2'), 150);
      expect(
        find.text('Round: 0 delivered before, 2 this visit'),
        findsOneWidget,
      );
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(find.text('Reason required'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
