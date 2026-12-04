import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/screens/rider/receipt_acknowledgement_screen.dart';

void main() {
  testWidgets(
    'delivery acknowledgement does not load or show a receipt before saving',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ReceiptAcknowledgementScreen(
            accId: 1,
            orderId: 123,
            bottleCount: 2,
            pickup: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('View receipt'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.textContaining('Unable to load receipt'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Skip acknowledgement'), findsOneWidget);
    },
  );
  testWidgets('orientation choices preserve the receiver and signature', (
    tester,
  ) async {
    final orientations = <dynamic>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: ReceiptAcknowledgementScreen(
          accId: 1,
          riderName: 'Juan Cruz',
          initialReceiverName: 'Customer name',
          orderId: 0,
          bottleCount: 2,
          pickup: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Customer name',
    );
    await tester.enterText(find.byType(TextField), 'Receiver');
    await tester.pumpAndSettle();
    expect(
      find.text('I acknowledge that the rider picked up 2 bottles from me.'),
      findsOneWidget,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Signature orientation'), findsNothing);
    await tester.ensureVisible(find.text('Add signature'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add signature'));
    await tester.pumpAndSettle();
    final canvas = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter.runtimeType.toString() == '_SignaturePainter',
    );
    await tester.ensureVisible(canvas);
    final start = tester.getCenter(canvas);
    final gesture = await tester.startGesture(start);
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(start + Offset(i * 6, i * 2));
      await tester.pump();
    }
    await gesture.up();
    await tester.tap(find.byTooltip('Signature orientation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Horizontal (landscape)'));
    await tester.pumpAndSettle();
    expect(orientations.last, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    await tester.tap(find.text('Done signing'));
    await tester.pumpAndSettle();
    expect(orientations.last, isEmpty);
    expect(find.byTooltip('Signature orientation'), findsNothing);
    expect(find.text('Receiver'), findsOneWidget);
    expect(find.text('Edit signature'), findsOneWidget);
    await tester.ensureVisible(find.text('Use signed acknowledgement'));
    await tester.tap(find.text('Use signed acknowledgement'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the receiver name and draw a signature.'),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
    expect(orientations.last, isEmpty);
  });
}
