import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/order_details.dart';
import 'package:syawla/models/assigned_order.dart';

void main() {
  test(
    'rider uses server promo line totals instead of regular bottle price',
    () {
      for (final entry in {3: 100, 4: 135, 6: 205}.entries) {
        final item = OrderItemDetails.fromJson({
          'OrderItemID': 1,
          'BottleTypeID': 1,
          'BottleType': 'Round',
          'Quantity': entry.key,
          'UnitPrice': 40,
          'ItemTotal': entry.value,
        });
        expect(item.totalAmount, entry.value.toDouble());
        final assigned = AssignedOrderItem.fromJson({
          'OrderItemID': 1,
          'BottleTypeID': 1,
          'BottleType': 'Round',
          'Quantity': entry.key,
          'UnitPrice': 40,
          'ItemTotal': entry.value,
        });
        expect(assigned.totalAmount, entry.value.toDouble());
      }
    },
  );
  test('rider retains older API total and regular-price fallbacks', () {
    final row = <String, dynamic>{
      'OrderItemID': 1,
      'BottleTypeID': 1,
      'BottleType': 'Slim',
      'Quantity': 4,
      'UnitPrice': 40,
    };
    expect(
      OrderItemDetails.fromJson({...row, 'TotalAmount': 140}).totalAmount,
      140,
    );
    expect(OrderItemDetails.fromJson(row).totalAmount, 160);
  });
}
