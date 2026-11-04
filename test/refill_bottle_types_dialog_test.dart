import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/bottle_type.dart';
import 'package:syawla/widgets/common/refill_bottle_types_dialog.dart';

void main() {
  testWidgets('select all assigns the current type and can be cleared', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RefillBottleTypesDialog(
            bottleNumbers: const ['one', 'two', 'three'],
            bottleTypes: [
              BottleType(bottleTypeId: 1, bottleType: 'Round', price: 30),
              BottleType(bottleTypeId: 2, bottleType: 'Slim', price: 35),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Select all'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Round'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(find.text('3 of 3 bottles assigned'), findsOneWidget);
    expect(
      tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .every((tile) => tile.value == true),
      isTrue,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Register and save refill'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Clear selection'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 3 bottles assigned'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Slim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(find.text('Slim'), findsNWidgets(4));
    expect(find.text('3 of 3 bottles assigned'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'small phone keeps actions visible with large text and long QRs',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => RefillBottleTypesDialog(
                    bottleNumbers: List.generate(
                      30,
                      (i) => 'external-bottle-with-long-qr-number-$i',
                    ),
                    bottleTypes: [
                      BottleType(
                        bottleTypeId: 1,
                        bottleType: 'Round gallon',
                        price: 30,
                      ),
                      BottleType(
                        bottleTypeId: 2,
                        bottleType: 'Slim gallon',
                        price: 35,
                      ),
                    ],
                  ),
                ),
                child: const Text('Review'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Back to scanning').hitTestable(), findsOneWidget);
      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'Round gallon'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Round gallon'));
      await tester.pumpAndSettle();
      final first = find.byKey(
        const ValueKey('refill-type-external-bottle-with-long-qr-number-0'),
      );
      await tester.ensureVisible(first);
      await tester.pumpAndSettle();
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(first).value, isTrue);
      expect(find.text('Back to scanning').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('select types in groups and revise assignments before saving', (
    tester,
  ) async {
    Map<String, BottleType>? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                saved = await showDialog<Map<String, BottleType>>(
                  context: context,
                  builder: (_) => RefillBottleTypesDialog(
                    bottleNumbers: const ['one', 'two', 'three'],
                    bottleTypes: [
                      BottleType(
                        bottleTypeId: 1,
                        bottleType: 'Round',
                        price: 30,
                      ),
                      BottleType(
                        bottleTypeId: 2,
                        bottleType: 'Slim',
                        price: 35,
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Review'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Register and save refill');
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Round'));
    await tester.pumpAndSettle();
    for (final number in ['one', 'two']) {
      await tester.ensureVisible(find.byKey(ValueKey('refill-type-$number')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('refill-type-$number')));
      await tester.pumpAndSettle();
    }
    expect(find.text('2 of 3 bottles assigned'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Slim'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Slim'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('refill-type-one')),
          )
          .value,
      isFalse,
    );
    // Moving an existing assignment to another type must not duplicate it.
    await tester.ensureVisible(find.byKey(const ValueKey('refill-type-two')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('refill-type-two')));
    await tester.pumpAndSettle();
    expect(find.text('2 of 3 bottles assigned'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('refill-type-three')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('refill-type-three')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Round'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Round'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey('refill-type-one')),
          )
          .value,
      isTrue,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved!.map((number, type) => MapEntry(number, type.bottleTypeId)), {
      'one': 1,
      'two': 2,
      'three': 2,
    });
    expect(tester.takeException(), isNull);
  });
}
