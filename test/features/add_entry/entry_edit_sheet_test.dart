import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/transaction_item.dart';
import 'package:hisaab_kitaab/features/add_entry/presentation/entry_edit_sheet.dart';
import 'package:hisaab_kitaab/features/customer_detail/providers/customer_detail_providers.dart';

void main() {
  testWidgets('letters do not change the saved amount', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          entryEditHistoryProvider.overrideWith((ref, id) async => []),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: EntryEditSheet(
              entry: TransactionItem(
                id: 'e1',
                type: TransactionType.gave,
                amount: 120,
                date: DateTime(2026, 1, 5),
                runningBalance: 120,
              ),
              customerName: 'Amy',
              flatNumber: 'B-2',
              role: const AdminRole(isDeveloper: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final amount = find.byType(TextField).first;

    await tester.enterText(amount, '10 shirts');

    expect(tester.widget<TextField>(amount).controller!.text, '120');
  });
}
