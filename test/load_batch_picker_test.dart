import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/widgets/common/load_batch_picker.dart';

void main() {
  testWidgets('Batch list scrolls on a small screen and returns the choice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<bool>(
                  context: context,
                  builder: (_) => LoadBatchPicker(
                    openId: 1,
                    trips: List.generate(
                      12,
                      (i) => {
                        'batchId': i + 1,
                        'batchCode': 'Batch ${i + 1}',
                        'count': i + 1,
                      },
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Batch 1'), findsOneWidget);
    expect(find.text('Continue open batch'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Batch 12'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Continue open batch'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
