import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/models/account.dart';
import 'package:syawla/screens/station_worker/bottle_state_scan_screen.dart';

void main() {
  testWidgets('condition scanner requires a reason before opening the camera', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BottleStateScanScreen(
          account: Account(
            accId: 3,
            accName: 'Worker',
            accEmail: '',
            accUsername: 'worker',
            accType: 'STATION_WORKER',
          ),
        ),
      ),
    );
    expect(find.text('Still usable'), findsOneWidget);
    expect(find.text('Unusable'), findsOneWidget);
    await tester.tap(find.text('Retired'));
    await tester.tap(find.text('Scan bottle'));
    await tester.pump();
    expect(find.text('Enter a reason before scanning.'), findsOneWidget);
    expect(find.text('Stop scanning'), findsNothing);
  });
}
