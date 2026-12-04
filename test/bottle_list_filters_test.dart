import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/widgets/common/bottle_list_filters.dart';

void main() {
  testWidgets('filter sheet applies and clears the selected bottle type', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          home: Scaffold(
            body: BottleListFilters(
              types: const ['Round', 'Square'],
              type: selected,
              date: null,
              onTypeChanged: (value) => setState(() => selected = value),
              onDateChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Filter by bottle type and Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All bottle types'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(selected, 'Round');
    expect(find.text('Filters (1 active)'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });
}
