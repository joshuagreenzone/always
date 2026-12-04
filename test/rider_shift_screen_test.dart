import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syawla/screens/rider/rider_shift_screen.dart';
import 'package:syawla/services/rider_shift_service.dart';

class ShiftFixture extends RiderShiftService {
  bool submitted = false;
  @override
  Future<Map<String, dynamic>> current(int actor) async => {
    'shifts': submitted
        ? []
        : [
            {
              'ShiftID': 7,
              'Status': 'OPEN',
              'StartedAt': '2026-11-26 08:00',
              'EndedAt': null,
            },
          ],
  };
  @override
  Future<Map<String, dynamic>> preview(int actor, int id) async => {
    'shift': {'ShiftID': 7, 'StartedAt': '2026-11-26 08:00'},
    'end': '2026-11-26 18:00',
    'summary': {
      'cashCents': 10000,
      'completed': [
        {'OrderID': 3},
      ],
      'deliveries': [],
      'vehicle': [
        {'BottleNumber': 'B-1'},
      ],
      'returns': [],
    },
  };
  @override
  Future<Map<String, dynamic>> submit(
    int actor,
    int id,
    int cash,
    String note,
  ) async {
    expect(actor, 1);
    expect(id, 7);
    expect(cash, 10000);
    submitted = true;
    return {};
  }
}

class BottleListShiftFixture extends ShiftFixture {
  @override
  Future<Map<String, dynamic>> preview(int actor, int id) async {
    final result = await super.preview(actor, id);
    final summary = result['summary'] as Map<String, dynamic>;
    summary['vehicle'] = [
      {'BottleNumber': 'R-1', 'BottleType': 'Round'},
      {'BottleNumber': 'S-1', 'BottleType': 'Slim'},
      {'BottleNumber': 'S-2'},
      {'BottleNumber': 'S-3'},
      {'BottleNumber': 'S-4'},
    ];
    summary['returns'] = [
      {'BottleNumber': 'R-2', 'BottleType': 'Round'},
    ];
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('rider reviews a shift and submits counted cash and bottles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = ShiftFixture();
    await tester.pumpWidget(
      MaterialApp(home: RiderShiftScreen(accId: 1, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Shift #7'));
    await tester.pumpAndSettle();
    expect(find.text('Started: November 26, 2026 · 8:00 AM'), findsOneWidget);
    expect(find.textContaining('Preview through'), findsNothing);
    expect(find.text('Recorded cash'), findsOneWidget);
    expect(find.text('₱100.00'), findsOneWidget);
    await tester.tap(find.text('Bottle list'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('B-1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('B-1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Cash handed over (₱)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Cash handed over (₱)'),
      '100',
    );
    expect(find.text('Bottles counted on vehicle'), findsNothing);
    expect(find.text('Bottles returned to station'), findsNothing);
    expect(find.text('Delivered bottle scans'), findsNothing);
    expect(find.text('Returned bottle scans'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Submit for review'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Submit for review'));
    await tester.pumpAndSettle();
    expect(service.submitted, isTrue);
    expect(find.text('Shift submitted for office review.'), findsOneWidget);
  });
  testWidgets('expands and scrolls through all bottles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderShiftScreen(accId: 1, service: BottleListShiftFixture()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Shift #7'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bottle list'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('6 bottles'), findsOneWidget);
    expect(find.text('Bottles on vehicle'), findsNothing);
    expect(find.text('R-1'), findsNothing);
    await tester.tap(find.text('Bottle list'));
    await tester.pumpAndSettle();
    expect(find.text('R-1'), findsOneWidget);
    expect(find.text('Unknown type'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    final list = find.byKey(const ValueKey('shift-bottle-list'));
    await tester.scrollUntilVisible(
      find.text('R-2'),
      100,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(find.text('Returned'), findsOneWidget);
    await tester.tap(find.text('Bottle list'));
    await tester.pumpAndSettle();
    expect(find.text('R-2'), findsNothing);
  });
}
