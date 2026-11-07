import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/models/bottle_condition.dart';
import 'package:syawla/models/order_details.dart';
import 'package:syawla/models/pickup_order.dart';
import 'package:syawla/screens/rider/pickup_scan_screen.dart';
import 'package:syawla/screens/rider/delivery_scan_screen.dart';
import 'package:syawla/screens/rider/delivery_confirmation_screen.dart';
import 'package:syawla/services/batch_scan_location.dart';
import 'package:syawla/services/scan_lookup_service.dart';
import 'package:syawla/services/vehicle_bottle_service.dart';
import 'package:syawla/services/bottle_service.dart';
import 'package:syawla/models/bottle_type.dart';
import 'package:syawla/widgets/common/bottle_scanner_view.dart';

import 'batch_scan_location_test.dart' as gps;
import 'pickup_scan_first_test.dart' as pickup;

class Lookup extends ScanLookupService {
  final bool unknown;
  final bool jump;
  Lookup({this.unknown = false, this.jump = false});
  final numbers = <String>[];
  @override
  Future<ScanLookup> get(int accId, String number, String eventType) async {
    numbers.add(number);
    return ScanLookup(
      BottleCondition(bottleNumber: number, condition: 'HEALTHY'),
      {
        'isCycleJump': unknown || jump,
        'previousScanEventId': unknown ? null : 7 + numbers.length,
        'previousEventType': unknown
            ? null
            : (['C', 'D'].contains(number) ? 'UNLOAD_SCAN' : 'PICKUP_SCAN'),
        'expectedPreviousEventType': eventType == 'PICKUP_SCAN'
            ? 'DELIVERY_SCAN'
            : 'LOAD_SCAN',
      },
      vehicle: {'bottleNumber': number},
      isNewUnregistered: unknown,
    );
  }
}

class Types extends BottleService {
  @override
  Future<List<BottleType>> getBottleTypes() async => [
    BottleType(bottleTypeId: 2, bottleType: 'Slim', price: 35),
  ];
}

class UnassignedRider extends pickup.PickupService {
  List<Map<String, dynamic>>? saved;
  @override
  Future<Map<String, dynamic>> completePickup({
    required Map<String, dynamic> acknowledgement,
    required int accId,
    required int orderId,
    required int deliveryId,
    required List<Map<String, dynamic>> bottles,
  }) async {
    expect(orderId, 0);
    expect(deliveryId, 0);
    saved = bottles;
    return {'unassignedPickup': true, 'pickedUpCount': bottles.length};
  }
}

Future<void> prepareBatch(WidgetTester tester) async {
  expect(find.text('Assign bottle types'), findsOneWidget);
  await tester.tap(find.widgetWithText(ChoiceChip, 'Slim'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Select all'));
  await tester.tap(find.text('Select all'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue to skip-scan reason'));
  await tester.pumpAndSettle();
  expect(find.text('Choose bottle ownership'), findsOneWidget);
  await tester.tap(find.text('All Customer'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue to skip-scan reason'));
  await tester.pumpAndSettle();
  expect(find.text('A step was skipped'), findsOneWidget);
  await tester.enterText(
    find.byType(TextField),
    'One reason for the whole batch',
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
  expect(find.text('A step was skipped'), findsNothing);
}

class Vehicle extends VehicleBottleService {
  @override
  Future<Map<String, dynamic>> verify(
    int accId,
    String number,
    String action,
  ) async =>
      throw StateError('Combined lookup must avoid another vehicle request.');
}

void main() {
  testWidgets(
    'unregistered pickup bypasses order lookup and saves owner and shared reason',
    (tester) async {
      final service = UnassignedRider();
      await tester.pumpWidget(
        MaterialApp(
          home: PickupScanScreen(
            account: Account(
              accId: 3,
              accName: 'Rider',
              accEmail: '',
              accUsername: 'rider',
              accType: 'RIDER',
            ),
            riderService: service,
            lookupService: Lookup(unknown: true),
            bottleService: Types(),
            batchLocation: BatchScanLocation(
              locate: () async => gps.position(14),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pickup.enter(tester, 'RG-9998');
      await pickup.enter(tester, 'RG-9999');
      expect(service.lookups, 0);
      expect(find.text('Assign bottle types'), findsNothing);
      await tester.tap(find.text('Confirm pickup'));
      await tester.pumpAndSettle();
      await prepareBatch(tester);
      expect(
        find.textContaining('without an order assignment'),
        findsOneWidget,
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(
        find.text('I acknowledge that the rider picked up 2 bottles from me.'),
        findsOneWidget,
      );
      expect(service.saved, isNull);
      await tester.ensureVisible(find.text('Use signed acknowledgement'));
      await tester.tap(find.text('Use signed acknowledgement'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter the receiver name and draw a signature.'),
        findsOneWidget,
      );
      expect(service.saved, isNull);
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Receiver Test');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add signature'));
      await tester.tap(find.text('Add signature'));
      await tester.pumpAndSettle();
      final pad = find.byWidgetPredicate(
        (w) => w is GestureDetector && w.onPanStart != null,
      );
      await tester.ensureVisible(pad);
      final gesture = await tester.startGesture(tester.getCenter(pad));
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveBy(const Offset(25, -10));
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveBy(const Offset(25, 10));
      await tester.pump(const Duration(milliseconds: 20));
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(Offset(i.isEven ? 10 : -10, 0));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done signing'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Use signed acknowledgement'));
      await tester.tap(find.text('Use signed acknowledgement'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter the receiver name and draw a signature.'),
        findsNothing,
      );
      expect(find.text('Use signed acknowledgement'), findsNothing);
      expect(service.saved, hasLength(2));
      expect(service.saved!.map((b) => b['bottleOwner']), [
        'CUSTOMER',
        'CUSTOMER',
      ]);
      expect(service.saved!.map((b) => b['jumpReason']), [
        'One reason for the whole batch',
        'One reason for the whole batch',
      ]);
      expect(find.text('Pickup Completed'), findsOneWidget);
    },
  );
  for (final unknown in [false, true]) {
    testWidgets('pickup batch GPS and deferred details; unknown=$unknown', (
      tester,
    ) async {
      var fixes = 0;
      final lookup = Lookup(unknown: unknown, jump: !unknown);
      await tester.pumpWidget(
        MaterialApp(
          home: PickupScanScreen(
            account: Account(
              accId: 3,
              accName: 'Rider',
              accEmail: '',
              accUsername: 'rider',
              accType: 'RIDER',
            ),
            riderService: pickup.PickupService(),
            bottleService: Types(),
            order: PickupOrder(
              deliveryId: 42,
              orderId: 42,
              accId: 3,
              customerId: 1,
              customerName: 'Customer',
              bottleTypes: const [],
              quantity: 2,
              deliveredBottleCount: 2,
              pickedUpBottleCount: 0,
              remainingBottleCount: 2,
              deliveryDateTime: DateTime(2026),
              deliveryStatus: 'DELIVERED',
            ),
            lookupService: lookup,
            batchLocation: BatchScanLocation(
              locate: () async {
                fixes++;
                return gps.position(14);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final number in ['A', 'B']) {
        await pickup.enter(tester, number);
      }
      expect(fixes, 1);
      expect(lookup.numbers, ['A', 'B']);
      expect(find.text('Confirm pickup'), findsOneWidget);
      expect(find.text('Assign bottle types'), findsNothing);
      expect(find.text('A step was skipped'), findsNothing);
      if (unknown) {
        await tester.tap(find.text('Confirm pickup'));
        await tester.pumpAndSettle();
        await prepareBatch(tester);
        expect(find.text('Confirm Pickup'), findsOneWidget);
      } else {
        await tester.tap(find.text('Confirm pickup'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('2 bottles · Last scan: pickup'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel scan'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Pickup'), findsNothing);
        await tester.tap(find.text('Confirm pickup'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Shared pickup reason');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Pickup'), findsOneWidget);
      }
    });
  }

  for (final unknown in [false, true]) {
    testWidgets('delivery batch GPS and deferred details; unknown=$unknown', (
      tester,
    ) async {
      final numbers = unknown ? ['A', 'B'] : ['A', 'B', 'C', 'D'];
      var fixes = 0;
      final lookup = Lookup(unknown: unknown, jump: !unknown);
      await tester.pumpWidget(
        MaterialApp(
          home: DeliveryScanScreen(
            account: Account(
              accId: 3,
              accName: 'Rider',
              accEmail: '',
              accUsername: 'rider',
              accType: 'RIDER',
            ),
            order: OrderDetails(
              orderId: 1,
              customerId: 1,
              customerName: 'Customer',
              items: const [],
              totalQuantity: numbers.length,
              totalAmount: 30,
              orderDateTime: DateTime(2026),
              orderStatus: 'ASSIGNED',
              paymentStatus: 'UNPAID',
              deliveryId: 1,
              deliveryDateTime: DateTime(2026),
              deliveryStatus: 'ASSIGNED',
            ),
            lookupService: lookup,
            bottleService: Types(),
            vehicleService: Vehicle(),
            batchLocation: BatchScanLocation(
              locate: () async {
                fixes++;
                return gps.position(14);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final number in numbers) {
        final scanner = tester.widget<BottleScannerView>(
          find.byType(BottleScannerView),
        );
        final processing = scanner.onDetect(
          BarcodeCapture(
            barcodes: [Barcode(rawValue: number, format: BarcodeFormat.qrCode)],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Choose bottle type'), findsNothing);
        expect(find.text('A step was skipped'), findsNothing);
        expect(find.text('Assign bottle types'), findsNothing);
        await processing;
      }
      expect(fixes, 1);
      expect(lookup.numbers, numbers);
      await tester.tap(find.text('Confirm Delivery (${numbers.length})'));
      await tester.pumpAndSettle();
      if (unknown) await prepareBatch(tester);
      if (!unknown) {
        for (final status in ['pickup', 'return to station']) {
          expect(
            find.textContaining('2 bottles · Last scan: $status'),
            findsOneWidget,
          );
          await tester.enterText(
            find.byType(TextField),
            'Shared $status reason',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
        }
        expect(find.text('A step was skipped'), findsNothing);
      }
      final confirmation = tester.widget<DeliveryConfirmationScreen>(
        find.byType(DeliveryConfirmationScreen),
      );
      expect(
        confirmation.scannedBottles.map((b) => b['latitude']),
        List.filled(numbers.length, 14),
      );
      expect(
        confirmation.scannedBottles.map((b) => b['longitude']),
        List.filled(numbers.length, 121),
      );
      expect(
        confirmation.scannedBottles.map((b) => b['accuracy']),
        List.filled(numbers.length, 5),
      );
      if (unknown) {
        expect(confirmation.scannedBottles.map((b) => b['bottleOwner']), [
          'CUSTOMER',
          'CUSTOMER',
        ]);
      }
      if (!unknown) {
        expect(confirmation.scannedBottles.map((b) => b['jumpReason']), [
          'Shared pickup reason',
          'Shared pickup reason',
          'Shared return to station reason',
          'Shared return to station reason',
        ]);
        expect(
          confirmation.scannedBottles.map((b) => b['previousScanEventId']),
          [8, 9, 10, 11],
        );
      }
      if (unknown) {
        expect(confirmation.scannedBottles.map((b) => b['bottleTypeId']), [
          2,
          2,
        ]);
        expect(confirmation.scannedBottles.map((b) => b['jumpReason']), [
          'One reason for the whole batch',
          'One reason for the whole batch',
        ]);
      }
    });
  }
}
