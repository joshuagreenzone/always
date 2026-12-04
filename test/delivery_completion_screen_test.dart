import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/services/rider_service.dart';
import 'package:syawla/screens/rider/delivery_completion_screen.dart';
import 'package:syawla/widgets/order_receipt.dart';

class ReceiptService extends RiderService {
  int requests = 0;
  bool fail = false;
  String? deliveredAt = '2026-11-13 14:35:00';

  @override
  Future<Map<String, dynamic>> getReceipt({
    required int accId,
    required int orderId,
  }) async {
    requests++;
    if (fail) throw Exception('Connection unavailable');
    return {
      'receiptNumber': 'ALW-${orderId.toString().padLeft(5, '0')}',
      'order': {
        'OrderID': orderId,
        'OrderDateTime': '2026-11-12 08:00:00',
        'DeliveryDateTime': deliveredAt,
        'PaymentStatus': 'PARTIALLY_PAID',
        'CustomerName': 'Maria',
        'RiderName': 'Juan',
      },
      'items': [],
      'quantity': 4,
      'total': 165,
      'billableAmount': 165,
      'paidAmount': 100,
      'outstandingAmount': 65,
    };
  }
}

void main() {
  Future<void> open(
    WidgetTester tester,
    ReceiptService service, {
    List<int> orderIds = const [45],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(
                      title: const Text('Review account delivery'),
                    ),
                    body: TextButton(
                      onPressed: () => showDeliveryCompletionScreen(
                        context: context,
                        title: 'Delivery complete',
                        message: 'Order #45 delivered successfully.',
                        riderService: service,
                        accId: 1,
                        orderIds: orderIds,
                      ),
                      child: const Text('Save delivery'),
                    ),
                  ),
                ),
              ),
              child: const Text('Complete'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    expect(service.requests, 0);
    await tester.tap(find.text('Save delivery'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'completion screen shows refreshed receipt and payment values on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = ReceiptService();
      await open(tester, service);
      expect(find.text('Delivery complete'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('Review account delivery', skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(OrderReceipt), findsOneWidget);
      expect(find.text('Nov 13, 2026 02:35 PM'), findsOneWidget);
      expect(find.text('PARTIALLY PAID'), findsOneWidget);
      expect(find.text('\u20b1100.00'), findsOneWidget);
      expect(find.text('\u20b165.00'), findsOneWidget);
      expect(service.requests, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final systemBack in [false, true]) {
    testWidgets(
      '${systemBack ? 'System Back' : 'Done'} returns home after completion',
      (tester) async {
        await open(tester, ReceiptService());
        if (systemBack) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.text('Done'));
        }
        await tester.pumpAndSettle();
        expect(find.text('Complete'), findsOneWidget);
        expect(find.byType(DeliveryCompletionScreen), findsNothing);
        expect(
          find.text('Review account delivery', skipOffstage: false),
          findsNothing,
        );
      },
    );
  }
  testWidgets('completion includes a saved receipt for each order', (
    tester,
  ) async {
    final service = ReceiptService();
    await open(tester, service, orderIds: [45, 46]);
    expect(find.text('ALW-00045'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey(46)),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('ALW-00046'), findsOneWidget);
    expect(service.requests, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'receipt retry loads saved receipt and incomplete delivery shows a dash',
    (tester) async {
      final service = ReceiptService()..fail = true;
      await open(tester, service);
      expect(find.textContaining('Order #45 is saved.'), findsOneWidget);
      service.fail = false;
      service.deliveredAt = null;
      await tester.tap(find.text('Retry receipt'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderReceipt), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
      expect(service.requests, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
