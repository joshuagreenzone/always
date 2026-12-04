import 'package:flutter/material.dart';

import '../../models/refill.dart';
import 'bottle_list_filters.dart';

class RefillFilters extends StatelessWidget {
  const RefillFilters({
    super.key,
    required this.refills,
    required this.type,
    required this.date,
    required this.onTypeChanged,
    required this.onDateChanged,
  });
  final List<Refill> refills;
  final String? type;
  final DateTime? date;
  final ValueChanged<String?> onTypeChanged;
  final ValueChanged<DateTime?> onDateChanged;

  static List<Refill> apply(
    List<Refill> refills,
    String? type,
    DateTime? date,
  ) => refills.where((refill) {
    final local = refill.refillDateTime.toLocal();
    return (type == null || refill.bottleType == type) &&
        (date == null || DateUtils.isSameDay(local, date));
  }).toList();

  @override
  Widget build(BuildContext context) => BottleListFilters(
    types: refills.map((item) => item.bottleType),
    type: type,
    date: date,
    dateLabel: 'Refill date',
    onTypeChanged: onTypeChanged,
    onDateChanged: onDateChanged,
  );
}
