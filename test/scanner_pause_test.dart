import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/models/order_details.dart';
import 'package:syawla/models/pickup_order.dart';
import 'package:syawla/screens/rider/delivery_scan_screen.dart';
import 'package:syawla/screens/rider/pickup_scan_screen.dart';
import 'package:syawla/services/batch_scan_location.dart';
import 'package:syawla/services/scan_lookup_service.dart';
import 'package:syawla/widgets/common/bottle_scanner_view.dart';

import 'batch_scan_location_test.dart' as gps;
import 'delivery_batch_location_test.dart' as fixtures;
import 'pickup_scan_first_test.dart' as pickup;

class TestScanner extends MobileScannerController {
  TestScanner() : super(autoStart: false);
  int starts = 0;
  int stops = 0;
  @override
  Future<void> start({
    CameraFacing? cameraDirection,
    CameraLensType? cameraLensType,
  }) async {
    starts++;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

class RecoverableLookup extends fixtures.Lookup {
  bool fail = false;
  @override
  Future<ScanLookup> get(int accId, String number, String eventType) async {
    if (fail) throw Exception('Unable to check bottle. Try again.');
    return super.get(accId, number, eventType);
  }
}

PickupOrder fourBottlePickup() => PickupOrder(
  deliveryId: 42,
  orderId: 42,
  accId: 3,
  customerId: 2,
  customerName: 'Customer',
  quantity: 4,
  bottleTypes: const [],
  deliveredBottleCount: 4,
  pickedUpBottleCount: 0,
  remainingBottleCount: 4,
  deliveryDateTime: DateTime(2026),
  deliveryStatus: 'DELIVERED',
);

class FourBottlePickupService extends pickup.PickupService {
  @override
  Future<PickupOrder> getPickupOrderForBottle(
    int accId,
    String bottleNumber, {
    int? expectedOrderId,
    int? expectedDeliveryId,
  }) async => fourBottlePickup();
}

void main() {
  final account = Account(
    accId: 3,
    accName: 'Rider',
    accEmail: '',
    accUsername: 'rider',
    accType: 'RIDER',
  );
  for (final collecting in [false, true]) {
    Future<void> open(
      WidgetTester tester,
      TestScanner camera,
      RecoverableLookup lookup,
    ) async {
      final date = DateTime(2026);
      await tester.pumpWidget(
        MaterialApp(
          home: collecting
              ? PickupScanScreen(
                  account: account,
                  scannerController: camera,
                  lookupService: lookup,
                  riderService: FourBottlePickupService(),
                  batchLocation: BatchScanLocation(
                    locate: () async => gps.position(14),
                  ),
                  order: PickupOrder(
                    deliveryId: 42,
                    orderId: 42,
                    accId: 3,
                    customerId: 2,
                    customerName: 'Customer',
                    quantity: 4,
                    bottleTypes: const [],
                    deliveredBottleCount: 4,
                    pickedUpBottleCount: 0,
                    remainingBottleCount: 4,
                    deliveryDateTime: date,
                    deliveryStatus: 'DELIVERED',
                  ),
                )
              : DeliveryScanScreen(
                  account: account,
                  scannerController: camera,
                  lookupService: lookup,
                  vehicleService: fixtures.Vehicle(),
                  batchLocation: BatchScanLocation(
                    locate: () async => gps.position(14),
                  ),
                  order: OrderDetails(
                    orderId: 42,
                    customerId: 2,
                    customerName: 'Customer',
                    items: const [],
                    totalQuantity: 4,
                    totalAmount: 140,
                    orderDateTime: date,
                    orderStatus: 'ASSIGNED',
                    paymentStatus: 'UNPAID',
                    deliveryId: 42,
                    deliveryDateTime: date,
                    deliveryStatus: 'ASSIGNED',
                  ),
                ),
        ),
      );
      await tester.pumpAndSettle();
    }

    BottleScannerView scanner(WidgetTester tester) =>
        tester.widget<BottleScannerView>(find.byType(BottleScannerView));
    Future<void> scan(WidgetTester tester, String number) async {
      final pending = scanner(tester).onDetect(
        BarcodeCapture(
          barcodes: [Barcode(rawValue: number, format: BarcodeFormat.qrCode)],
        ),
      );
      await tester.pumpAndSettle();
      await pending;
    }

    testWidgets(
      '${collecting ? 'Pickup' : 'Delivery'} stops at 4/4 and reopens only after removal',
      (tester) async {
        final camera = TestScanner();
        await open(tester, camera, RecoverableLookup());
        for (final number in ['B0', 'B1', 'B2', 'B3']) {
          await scan(tester, number);
        }
        expect(scanner(tester).paused, isTrue);
        expect(scanner(tester).pausedTitle, 'All bottles scanned');
        expect(scanner(tester).onResume, isNull);
        expect(find.byTooltip('Remove B3 from scanned list'), findsOneWidget);
        expect(camera.stops, greaterThan(0));
        final remove = find.byTooltip('Remove B0 from scanned list');
        await tester.ensureVisible(remove);
        await tester.pumpAndSettle();
        await tester.tap(remove);
        await tester.pumpAndSettle();
        expect(scanner(tester).paused, isTrue);
        expect(scanner(tester).onResume, isNotNull);
        await tester.ensureVisible(find.text('Open scanner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open scanner'));
        await tester.pumpAndSettle();
        expect(camera.starts, 1);
        expect(scanner(tester).paused, isFalse);
        await scan(tester, 'Replacement');
        expect(scanner(tester).pausedTitle, 'All bottles scanned');
        expect(scanner(tester).onResume, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      '${collecting ? 'Pickup' : 'Delivery'} error preserves list and provides scanner recovery',
      (tester) async {
        final camera = TestScanner();
        final lookup = RecoverableLookup();
        await open(tester, camera, lookup);
        await scan(tester, 'Good');
        lookup.fail = true;
        await scan(tester, 'Retry');
        expect(scanner(tester).paused, isTrue);
        expect(
          scanner(tester).pausedMessage,
          'Unable to check bottle. Try again.',
        );
        expect(find.byTooltip('Remove Good from scanned list'), findsOneWidget);
        expect(find.byTooltip('Remove Retry from scanned list'), findsNothing);
        lookup.fail = false;
        await tester.ensureVisible(find.text('Open scanner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open scanner'));
        await tester.pumpAndSettle();
        expect(scanner(tester).paused, isFalse);
        await scan(tester, 'Retry');
        expect(
          find.byTooltip('Remove Retry from scanned list'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
