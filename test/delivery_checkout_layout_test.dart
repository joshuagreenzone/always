import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/screens/rider/account_delivery_review_screen.dart';
import 'package:syawla/screens/rider/delivery_completion_screen.dart';
import 'package:syawla/screens/rider/receipt_acknowledgement_screen.dart';

import 'account_delivery_review_test.dart' as fixtures;

void main() {
  setUpAll(() async {
    final fontPath = Platform.environment['SYAWLA_UI_FONT'];
    if (fontPath != null) {
      final loader = FontLoader('Roboto')
        ..addFont(
          Future.value(
            ByteData.sublistView(await File(fontPath).readAsBytes()),
          ),
        );
      await loader.load();
    }
    final iconsPath = Platform.environment['SYAWLA_UI_ICONS'];
    if (iconsPath != null) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(await File(iconsPath).readAsBytes()),
          ),
        );
      await icons.load();
    }
    final monoPath = Platform.environment['SYAWLA_UI_MONO'];
    if (monoPath != null) {
      final mono = FontLoader('monospace')
        ..addFont(
          Future.value(
            ByteData.sublistView(await File(monoPath).readAsBytes()),
          ),
        );
      await mono.load();
    }
  });

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    final directory = Platform.environment['SYAWLA_UI_CAPTURE_DIR'];
    if (directory == null) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File('$directory/$name.png')
          .writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  for (final largeText in [false, true]) {
    testWidgets(
      'Completed delivery receipt fits phone, large text $largeText',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(largeText ? 1.4 : 1)),
                child: child!,
              ),
              home: DeliveryCompletionScreen(
                title: 'Delivery complete',
                message:
                    'Two orders delivered. Payment recorded: \u20b1250.00.',
                riderService: fixtures.CheckoutService(),
                accId: 1,
                orderIds: const [1, 2],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Done').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capture(
          tester,
          key,
          'delivery-complete${largeText ? '-large-text' : ''}',
        );
        await tester.drag(find.byType(ListView), const Offset(0, -900));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
    for (final acknowledgement in [false, true]) {
      testWidgets(
        '${acknowledgement ? 'Acknowledgement' : 'Review'} fits phone, large text $largeText',
        (tester) async {
          tester.view.physicalSize = largeText
              ? const Size(360, 640)
              : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(largeText ? 1.4 : 1),
                  ),
                  child: child!,
                ),
                home: acknowledgement
                    ? const ReceiptAcknowledgementScreen(
                        accId: 1,
                        orderId: 0,
                        bottleCount: 5,
                        pickup: false,
                        deliveryBottles: {
                          101: ['BTL-001', 'BTL-002', 'BTL-003'],
                          102: ['BTL-004', 'BTL-005'],
                        },
                      )
                    : AccountDeliveryReviewScreen(
                        account: Account(
                          accId: 1,
                          accName: 'Rider',
                          accEmail: '',
                          accUsername: 'rider',
                          accType: 'RIDER',
                        ),
                        customerId: 1,
                        bottles: const [],
                        riderService: fixtures.CheckoutService(),
                        preview: {
                          'snapshot': 'test',
                          'allocations': [
                            fixtures.allocation(1, 3, [
                              fixtures.item(1, 'Round', 3),
                              fixtures.item(2, 'Slim', 2),
                            ]),
                            fixtures.allocation(2, 2, [
                              fixtures.item(1, 'Round', 5),
                            ]),
                          ],
                        },
                      ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await capture(
            tester,
            key,
            '${acknowledgement ? 'acknowledgement' : 'review'}${largeText ? '-large-text' : ''}',
          );
          await tester.scrollUntilVisible(
            find.byType(TextField),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.byType(TextField), findsOneWidget);
          if (acknowledgement) {
            expect(
              find.text('Skip acknowledgement').hitTestable(),
              findsOneWidget,
            );
            expect(
              find.text('Use signed acknowledgement').hitTestable(),
              findsOneWidget,
            );
            await tester.scrollUntilVisible(
              find.text('Add signature'),
              120,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await capture(
              tester,
              key,
              'signature${largeText ? '-large-text' : ''}',
            );
          } else {
            expect(
              find.text('Continue to payment').hitTestable(),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
