import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/widgets/common/bottle_owners_dialog.dart';

void main() {
  testWidgets(
    'ownership is required and supports mixed Company/Customer bottles',
    (tester) async {
      Map<String, String>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<Map<String, String>>(
                    context: context,
                    builder: (_) => const BottleOwnersDialog(
                      bottleNumbers: ['RG-1', 'SG-2'],
                    ),
                  );
                },
                child: const Text('Prepare'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Prepare'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue to skip-scan reason'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('All Company'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customer bottle').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to skip-scan reason'));
      await tester.pumpAndSettle();
      expect(result, {'RG-1': 'COMPANY', 'SG-2': 'CUSTOMER'});
      expect(tester.takeException(), isNull);
    },
  );
}
