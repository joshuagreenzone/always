import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/order_details.dart';
import 'package:syawla/models/assigned_order.dart';

void main() {
  Map<String, dynamic> data() => {
    'OrderID': 1,
    'CustomerID': 2,
    'CustomerName': 'Customer',
    'OrderDateTime': '2026-11-12 08:00:00',
    'OrderStatus': 'PENDING',
    'PaymentStatus': 'UNPAID',
    'DeliveryID': 1,
    'DeliveryDateTime': '2026-11-12 08:00:00',
    'DeliveryStatus': 'ASSIGNED',
    'DeliveryFee': '25.00',
    'TotalAmount': '95.00',
    'items': [
      {
        'OrderItemID': 1,
        'BottleTypeID': 1,
        'BottleType': 'Slim',
        'Quantity': 2,
        'UnitPrice': 35,
        'ItemTotal': 70,
      },
    ],
  };
  test('saved API totals include delivery fee exactly once', () {
    final details = OrderDetails.fromJson(data());
    final assigned = AssignedOrder.fromJson(data());
    expect(details.deliveryFee, 25);
    expect(details.bottleSubtotal, 70);
    expect(details.totalAmount, 95);
    expect(assigned.deliveryFee, 25);
    expect(assigned.totalAmount, 95);
  });
  test('fallback totals include fee and older payloads default to zero', () {
    final json = data()..remove('TotalAmount');
    expect(OrderDetails.fromJson(json).totalAmount, 95);
    expect(AssignedOrder.fromJson(json).totalAmount, 95);
    json.remove('DeliveryFee');
    expect(OrderDetails.fromJson(json).totalAmount, 70);
    expect(AssignedOrder.fromJson(json).deliveryFee, 0);
  });
}
