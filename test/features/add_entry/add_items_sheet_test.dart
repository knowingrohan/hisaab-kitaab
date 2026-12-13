import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/features/add_entry/presentation/add_items_sheet.dart';

void main() {
  testWidgets('amount Next moves focus to the single-line piece-count note', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: AddItemsSheet(
              customerId: 'resident',
              customerName: 'Amy',
              flatNumber: 'B-2',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    final amount = fields.first;
    final note = fields.last;
    await tester.enterText(amount, '100');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();

    final noteField = tester.widget<TextField>(note);
    expect(noteField.focusNode?.hasFocus, isTrue);
    expect(noteField.maxLines, 1);
    expect(noteField.keyboardType, TextInputType.text);
    tester.testTextInput.enterText('19+1');
    await tester.pump();
    expect(noteField.controller?.text, '19+1');
  });

  testWidgets('amount ignores letters', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: AddItemsSheet(
              customerId: 'resident',
              customerName: 'Amy',
              flatNumber: 'B-2',
            ),
          ),
        ),
      ),
    );
    final amount = find.byType(TextField).first;

    await tester.enterText(amount, '10 shirts, 5 pants');

    expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
  });
}
