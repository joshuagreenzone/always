import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:syawla/widgets/common/bottle_scanner_view.dart';

BarcodeCapture qr(String value) => BarcodeCapture(
  barcodes: [Barcode(rawValue: value, format: BarcodeFormat.qrCode)],
);

class FailingCamera extends MobileScannerController {
  FailingCamera() : super(autoStart: false);
  int attempts = 0;
  @override
  Future<void> start({
    CameraFacing? cameraDirection,
    CameraLensType? cameraLensType,
  }) async {
    attempts++;
    throw StateError('Camera did not start');
  }

  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets(
    'scanner stream failure offers recovery instead of a black preview',
    (tester) async {
      final controller = FailingCamera();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 260,
              child: BottleScannerView(
                controller: controller,
                onDetect: (_) async {},
              ),
            ),
          ),
        ),
      );
      tester
          .widget<MobileScanner>(find.byType(MobileScanner))
          .onDetectError(
            StateError('Camera stream failed'),
            StackTrace.current,
          );
      await tester.pumpAndSettle();
      expect(find.text('Camera unavailable'), findsOneWidget);
      expect(
        find.textContaining('Your scanned bottles are kept.'),
        findsOneWidget,
      );
      expect(find.text('Try Again'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.dispose();
    },
  );
  testWidgets(
    'camera errors show a recovery panel and retry failures stay visible',
    (tester) async {
      final controller = FailingCamera();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 260,
              child: BottleScannerView(
                controller: controller,
                onDetect: (_) async {},
              ),
            ),
          ),
        ),
      );
      controller.value = controller.value.copyWith(
        isInitialized: true,
        error: const MobileScannerException(
          errorCode: MobileScannerErrorCode.permissionDenied,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Camera unavailable'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
      await tester.ensureVisible(find.text('Try Again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(controller.attempts, 1);
      expect(find.text('Camera unavailable'), findsOneWidget);
      expect(
        find.text(
          'Unable to start the camera. Check camera permissions and try again.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.dispose();
    },
  );
  testWidgets(
    'serializes scans and accepts the next bottle without a cooldown',
    (tester) async {
      final controller = createBottleScannerController(autoStart: false);
      final pending = Completer<void>();
      final scans = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BottleScannerView(
              controller: controller,
              onDetect: (capture) async {
                scans.add(capture.barcodes.first.rawValue!);
                if (scans.length == 1) await pending.future;
              },
            ),
          ),
        ),
      );
      final camera = tester.widget<MobileScanner>(find.byType(MobileScanner));
      camera.onDetect!(qr('A'));
      await tester.pump();
      camera.onDetect!(qr('B'));
      await tester.pump();
      expect(scans, ['A']);
      pending.complete();
      await tester.pump();
      camera.onDetect!(qr('A'));
      await tester.pump();
      expect(scans, ['A']);
      camera.onDetect!(qr('B'));
      await tester.pump();
      expect(scans, ['A', 'B']);
      await tester.pumpWidget(const SizedBox());
      await controller.dispose();
    },
  );

  testWidgets(
    'ignores non-QR codes and disabled scanning; fits a small viewport',
    (tester) async {
      final controller = createBottleScannerController(autoStart: false);
      var scans = 0;
      Future<void> build({required bool enabled}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 240,
              child: BottleScannerView(
                controller: controller,
                enabled: enabled,
                onDetect: (_) async {
                  scans++;
                },
              ),
            ),
          ),
        ),
      );
      await build(enabled: true);
      tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
        BarcodeCapture(
          barcodes: [Barcode(rawValue: '123', format: BarcodeFormat.ean13)],
        ),
      );
      await tester.pump();
      expect(scans, 0);
      await build(enabled: false);
      tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
        qr('A'),
      );
      await tester.pump();
      expect(scans, 0);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Toggle torch'), findsNothing);
      expect(find.byTooltip('Switch camera'), findsNothing);
      expect(find.text('Scanner paused'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await controller.dispose();
    },
  );
}
