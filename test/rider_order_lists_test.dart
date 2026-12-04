import 'package:syawla/models/order_details.dart';
import 'package:syawla/screens/rider/delivery_scan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/models/assigned_order.dart';
import 'package:syawla/models/pickup_order.dart';
import 'package:syawla/screens/rider/assigned_orders_screen.dart';
import 'package:syawla/screens/rider/pickup_orders_screen.dart';
import 'package:syawla/services/rider_service.dart';

class OrderListService extends RiderService {
  bool fail = false;
  List<AssignedOrder>? orders;
  final date = DateTime(2026, 10, 22, 10);

  @override
  Future<List<AssignedOrder>> getAssignedOrders(int accId) async {
    if (fail) throw Exception('Orders unavailable');
    if (orders != null) return orders!;
    return [
      AssignedOrder(
        orderId: 140,
        customerId: 26,
        customerName: 'Customer with a long name',
        items: const [
          AssignedOrderItem(
            orderItemId: 1,
            bottleTypeId: 1,
            bottleType: '5-gallon round bottle',
            quantity: 3,
            unitPrice: 50,
            totalAmount: 150,
          ),
        ],
        totalQuantity: 3,
        totalAmount: 150,
        orderDateTime: date,
        orderStatus: 'PENDING',
        paymentStatus: 'UNPAID',
        deliveryId: 1,
        deliveryDateTime: date,
        deliveryStatus: 'OUT_FOR_DELIVERY',
      ),
    ];
  }

  @override
  Future<OrderDetails> getOrderDetails({
    required int orderId,
    required int accId,
  }) async {
    final order = (await getAssignedOrders(accId))
        .firstWhere((o) => o.orderId == orderId);
    return OrderDetails(
      orderId: order.orderId,
      customerId: order.customerId,
      customerName: order.customerName,
      items: [
        for (final item in order.items)
          OrderItemDetails(
            orderItemId: item.orderItemId,
            bottleTypeId: item.bottleTypeId,
            bottleType: item.bottleType,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            totalAmount: item.totalAmount,
          ),
      ],
      totalQuantity: order.totalQuantity,
      totalAmount: order.totalAmount,
      orderDateTime: order.orderDateTime,
      orderStatus: order.orderStatus,
      paymentStatus: order.paymentStatus,
      deliveryId: order.deliveryId,
      deliveryDateTime: order.deliveryDateTime,
      deliveryStatus: order.deliveryStatus,
    );
  }

  @override
  Future<List<PickupOrder>> getPickupOrders(int accId) async {
    if (fail) throw Exception('Orders unavailable');
    return [
      PickupOrder(
        deliveryId: 1,
        orderId: 140,
        accId: accId,
        customerId: 26,
        customerName: 'Customer with a long name',
        bottleTypes: const [
          PickupBottleType(
            bottleTypeId: 1,
            bottleType: '5-gallon round bottle',
            deliveredBottleCount: 3,
            pickedUpBottleCount: 1,
            remainingBottleCount: 2,
          ),
        ],
        quantity: 3,
        deliveredBottleCount: 3,
        pickedUpBottleCount: 1,
        remainingBottleCount: 2,
        deliveryDateTime: date,
        deliveryStatus: 'DELIVERED',
      ),
    ];
  }
}

void main() {
  final account = Account(
    accId: 3,
    accName: 'Rider',
    accEmail: '',
    accUsername: 'rider',
    accType: 'RIDER',
  );
  testWidgets('Deliveries group by customer ID and refresh account orders', (
    tester,
  ) async {
    final service = OrderListService();
    final original = (await service.getAssignedOrders(account.accId)).first;
    AssignedOrder order(int id, int customerId) => AssignedOrder(
      orderId: id,
      customerId: customerId,
      customerName: original.customerName,
      items: original.items,
      totalQuantity: original.totalQuantity,
      totalAmount: original.totalAmount,
      orderDateTime: original.orderDateTime,
      orderStatus: original.orderStatus,
      paymentStatus: original.paymentStatus,
      deliveryId: id,
      deliveryDateTime: original.deliveryDateTime,
      deliveryStatus: original.deliveryStatus,
    );
    service.orders = [original, order(141, 26), order(142, 27)];
    await tester.pumpWidget(
      MaterialApp(
        home: AssignedOrdersScreen(account: account, riderService: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('2 accounts'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey(26)));
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryScanScreen), findsOneWidget);
    final scan = tester.widget<DeliveryScanScreen>(
      find.byType(DeliveryScanScreen),
    );
    expect(scan.accountCustomerId, 26);
    expect(scan.order.totalQuantity, 6);
    service.orders = [order(142, 27)];
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('1 account'), findsOneWidget);
  });
  for (final pickup in [false, true]) {
    Widget screen(OrderListService service) => MaterialApp(
      home: pickup
          ? PickupOrdersScreen(account: account, riderService: service)
          : AssignedOrdersScreen(account: account, riderService: service),
    );

    testWidgets(
      '${pickup ? 'Pickup' : 'Delivery'} cards fit small screens with large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(screen(OrderListService()));
        await tester.pumpAndSettle();
        if (!pickup) {
          expect(find.text('Order #140'), findsNothing);
          await tester.scrollUntilVisible(
            find.text('Customer with a long name'),
            150,
            scrollable: find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Customer with a long name'));
          await tester.pumpAndSettle();
          await tester.tap(find.byType(ListTile));
          await tester.pumpAndSettle();
        }
        if (pickup) {
          expect(find.text('Order #140'), findsOneWidget);
          expect(find.text('2 left'), findsOneWidget);
          final action = find.text('Scan pickup bottles');
          await tester.scrollUntilVisible(action, 150);
          await tester.ensureVisible(action);
          await tester.pumpAndSettle();
          expect(action.hitTestable(), findsOneWidget);
        } else {
          expect(find.byType(DeliveryScanScreen), findsOneWidget);
          expect(find.text('Account delivery'), findsOneWidget);
          expect(find.text('Confirm Delivery (0)'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '${pickup ? 'Pickup' : 'Delivery'} list recovers after a failed load',
      (tester) async {
        final service = OrderListService()..fail = true;
        await tester.pumpWidget(screen(service));
        await tester.pumpAndSettle();
        expect(find.text('Orders unavailable'), findsOneWidget);
        service.fail = false;
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();
        expect(
          find.text(pickup ? 'Order #140' : 'Customer with a long name'),
          findsOneWidget,
        );
      },
    );
  }
}
