import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/widgets/common/scan_jump_dialog.dart';

void main() {
  for (final event in [
    'REFILL_SCAN',
    'LOAD_SCAN',
    'DELIVERY_SCAN',
    'PICKUP_SCAN',
    'UNLOAD_SCAN',
  ]) {
    testWidgets('$event groups reasons and preserves bottle metadata', (
      tester,
    ) async {
      final transitions = {
        for (var i = 0; i < 5; i++)
          'B-$i': <String, dynamic>{
            'isCycleJump': i != 4,
            'previousEventType': i < 2 ? 'PICKUP_SCAN' : 'UNLOAD_SCAN',
            'expectedPreviousEventType': 'LOAD_SCAN',
            'previousScanEventId': 100 + i,
            'bottleTypeId': i + 1,
          },
      };
      Map<String, Map<String, dynamic>>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await checkBatchScanJumps(
                    context: context,
                    eventType: event,
                    transitions: transitions,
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
      for (final status in ['pickup', 'return to station']) {
        expect(
          find.textContaining('2 bottles · Last scan: $status'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField), 'Reason for $status');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }
      expect(find.text('A step was skipped'), findsNothing);
      expect(result!['B-0']!['jumpReason'], 'Reason for pickup');
      expect(result!['B-1']!['jumpReason'], 'Reason for pickup');
      expect(result!['B-2']!['jumpReason'], 'Reason for return to station');
      expect(result!['B-3']!['jumpReason'], 'Reason for return to station');
      expect(result!['B-4']!['jumpReason'], isNull);
      for (var i = 0; i < 5; i++) {
        expect(result!['B-$i']!['previousScanEventId'], 100 + i);
        expect(result!['B-$i']!['bottleTypeId'], i + 1);
        expect(transitions['B-$i']!['jumpReason'], isNull);
      }
    });
  }

  testWidgets('cancelling a later group returns no partial changes', (
    tester,
  ) async {
    final transitions = {
      for (final type in ['PICKUP_SCAN', 'UNLOAD_SCAN'])
        type: <String, dynamic>{
          'isCycleJump': true,
          'previousEventType': type,
          'expectedPreviousEventType': 'LOAD_SCAN',
        },
    };
    Map<String, Map<String, dynamic>>? result = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await checkBatchScanJumps(
                  context: context,
                  eventType: 'DELIVERY_SCAN',
                  transitions: transitions,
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
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'First group reason');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel scan'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(
      transitions.values.every((value) => value['jumpReason'] == null),
      isTrue,
    );
  });
}
