import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/models/bottle.dart';
import 'package:syawla/models/bottle_condition.dart';
import 'package:syawla/models/bottle_type.dart';
import 'package:syawla/screens/refill/refill_screen.dart';
import 'package:syawla/services/batch_scan_location.dart';
import 'package:syawla/services/bottle_service.dart';
import 'package:syawla/services/refill_service.dart';
import 'package:syawla/services/scan_lookup_service.dart';
import 'package:syawla/widgets/common/bottle_scanner_view.dart';
import 'package:syawla/widgets/common/rider_scan_card.dart';

import 'batch_scan_location_test.dart' as gps;

class _Lookup extends ScanLookupService {
  final bool jump;
  _Lookup({this.jump = false});
  @override
  Future<ScanLookup> get(int accId, String number, String eventType) async =>
      ScanLookup(BottleCondition(bottleNumber: number, condition: 'HEALTHY'), {
        'isCycleJump': jump,
        'previousEventType': number == 'external-existing'
            ? 'LOAD_SCAN'
            : 'PICKUP_SCAN',
        'expectedPreviousEventType': 'UNLOAD_SCAN',
        'previousScanEventId': number == 'external-existing'
            ? 13
            : (number == 'A-9999' ? 11 : 12),
      }, isNewUnregistered: number != 'external-existing');
}

class _Types extends BottleService {
  int loads = 0;
  @override
  Future<List<BottleType>> getBottleTypes() async {
    loads++;
    return [BottleType(bottleTypeId: 9, bottleType: 'Round', price: 30)];
  }
}

class _Refills extends RefillService {
  @override
  Future<Map<String, dynamic>> previewSupplies(Map<int, int> counts) async => {
    'supplies': [
      {'name': 'Seal', 'expected': 3, 'available': 20},
    ],
    'missingTypes': <int>[],
  };
  int saves = 0;
  bool fail = false;
  Map<String, Map<String, dynamic>>? details;
  List<String>? numbers;
  @override
  Future<Bottle> verifyBottle(String number) async => Bottle(
    bottleId: 12,
    bottleNumber: number,
    bottleTypeId: 9,
    bottleType: 'Round',
    price: 30,
    bottleRegDateTime: DateTime(2026),
  );
  @override
  Future<Map<String, dynamic>> createRefillBatch({
    required int accId,
    required List<String> bottleNumbers,
    required double latitude,
    required double longitude,
    required double accuracy,
    Map<String, Map<String, dynamic>> jumpDetails = const {},
  }) async {
    saves++;
    numbers = bottleNumbers;
    details = {
      for (final entry in jumpDetails.entries)
        entry.key: Map<String, dynamic>.from(entry.value),
    };
    if (fail) throw RefillException('Save failed. Please retry.');
    return {'count': bottleNumbers.length};
  }
}

void main() {
  for (final action in [
    'continue',
    'cancel review',
    'cancel type',
    'failure',
    'grouped reasons',
    'cancel reason',
  ]) {
    testWidgets('unregistered refill: $action', (tester) async {
      tester.view.physicalSize = const Size(900, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _Refills()..fail = action == 'failure';
      final types = _Types();
      await tester.pumpWidget(
        MaterialApp(
          home: RefillScreen(
            account: Account(
              accId: 3,
              accName: 'Worker',
              accEmail: '',
              accUsername: 'worker',
              accType: 'STATION_WORKER',
            ),
            refillService: service,
            lookupService: _Lookup(
              jump: action == 'grouped reasons' || action == 'cancel reason',
            ),
            bottleService: types,
            batchLocation: BatchScanLocation(
              locate: () async => gps.position(14),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Start Scanning'));
      await tester.tap(find.text('Start Scanning'));
      await tester.pumpAndSettle();
      for (final number in ['A-9999', 'external-new', 'external-existing']) {
        await tester
            .widget<BottleScannerView>(find.byType(BottleScannerView))
            .onDetect(BarcodeCapture(barcodes: [Barcode(rawValue: number)]));
        await tester.pumpAndSettle();
        expect(find.text('A step was skipped'), findsNothing);
      }
      expect(types.loads, 0);
      expect(service.saves, 0);
      expect(find.text('Choose bottle type'), findsNothing);
      final pendingCards = tester
          .widgetList<RiderScanCard>(find.byType(RiderScanCard))
          .where((card) => card.color == Colors.orange.shade50);
      expect(pendingCards.length, 2);
      await tester.tap(find.text('Review and save refill'));
      await tester.pumpAndSettle();
      expect(find.text('These bottles are not registered'), findsOneWidget);
      expect(find.textContaining('A-9999\nexternal-new'), findsOneWidget);
      expect(service.saves, 0);
      if (action == 'cancel review') {
        await tester.tap(find.text('Continue Scanning'));
        await tester.pumpAndSettle();
        expect(service.saves, 0);
        expect(types.loads, 0);
      } else {
        await tester.tap(find.text('Continue'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        if (action == 'cancel type') {
          await tester.tap(find.text('Back to scanning'));
          await tester.pumpAndSettle();
          expect(service.saves, 0);
        } else {
          expect(find.byType(CheckboxListTile), findsNothing);
          await tester.tap(find.widgetWithText(ChoiceChip, 'Round'));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('refill-type-A-9999')));
          await tester.pump();
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Continue to review'),
                )
                .onPressed,
            isNull,
          );
          await tester.tap(
            find.byKey(const ValueKey('refill-type-external-new')),
          );
          await tester.pump();
          await tester.tap(find.text('Continue to review'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          if (action == 'cancel reason') {
            expect(
              find.textContaining('2 bottles · Last scan: pickup'),
              findsOneWidget,
            );
            await tester.tap(find.text('Cancel scan'));
            await tester.pumpAndSettle();
            expect(service.saves, 0);
            expect(find.text('A-9999'), findsOneWidget);
            expect(
              tester
                  .widget<FilledButton>(
                    find.widgetWithText(FilledButton, 'Review and save refill'),
                  )
                  .onPressed,
              isNotNull,
            );
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
            return;
          }
          if (action == 'grouped reasons') {
            for (final status in ['pickup', 'load for delivery']) {
              expect(find.textContaining('Last scan: $status'), findsOneWidget);
              await tester.enterText(
                find.byType(TextField),
                'Shared $status reason',
              );
              await tester.pump(const Duration(milliseconds: 400));
              await tester.tap(find.text('Continue'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
            }
            await tester.tap(find.text('Save batch'));
            await tester.pumpAndSettle();
            expect(
              service.details!['a-9999']!['jumpReason'],
              'Shared pickup reason',
            );
            expect(
              service.details!['external-new']!['jumpReason'],
              'Shared pickup reason',
            );
            expect(
              service.details!['external-existing']!['jumpReason'],
              'Shared load for delivery reason',
            );
            expect(
              service.details!['external-new']!['previousScanEventId'],
              12,
            );
          }
          if (action != 'grouped reasons') {
            expect(find.text('Review refill batch'), findsOneWidget);
            expect(find.text('Seal: 3 (20 available)'), findsOneWidget);
            expect(service.saves, 0);
            await tester.tap(find.text('Save batch'));
            await tester.pumpAndSettle();
          }
          expect(service.saves, 1);
          expect(service.numbers, [
            'A-9999',
            'external-new',
            'external-existing',
          ]);
          expect(service.details!['a-9999']!['bottleTypeId'], 9);
          expect(service.details!['external-new']!['bottleTypeId'], 9);
          if (action == 'failure') {
            expect(find.text('Save failed. Please retry.'), findsWidgets);
            expect(find.text('A-9999'), findsOneWidget);
          } else {
            expect(find.text('A-9999'), findsNothing);
          }
        }
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
