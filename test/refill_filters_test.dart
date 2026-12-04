import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/refill.dart';
import 'package:syawla/widgets/common/refill_filters.dart';

void main() {
  Refill item(int id, String type, DateTime date) => Refill(
    refillId: id,
    bottleId: id,
    bottleNumber: '$id',
    bottleTypeId: id,
    bottleType: type,
    price: 1,
    refillDateTime: date,
  );
  test('filters by bottle type and local refill date together', () {
    final items = [
      item(1, 'Round', DateTime(2026, 11, 18, 9)),
      item(2, 'Square', DateTime(2026, 11, 18)),
      item(3, 'Round', DateTime(2026, 11, 19)),
    ];
    expect(RefillFilters.apply(items, null, null), hasLength(3));
    expect(RefillFilters.apply(items, 'Round', null).map((e) => e.refillId), [
      1,
      3,
    ]);
    expect(
      RefillFilters.apply(
        items,
        null,
        DateTime(2026, 11, 18),
      ).map((e) => e.refillId),
      [1, 2],
    );
    expect(
      RefillFilters.apply(
        items,
        'Round',
        DateTime(2026, 11, 18),
      ).single.refillId,
      1,
    );
    expect(
      RefillFilters.apply(items, 'Square', DateTime(2026, 11, 19)),
      isEmpty,
    );
  });
}
