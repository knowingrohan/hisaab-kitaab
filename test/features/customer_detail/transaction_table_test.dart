import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/transaction_item.dart';
import 'package:hisaab_kitaab/features/customer_detail/presentation/widgets/transaction_table.dart';

void main() {
  testWidgets('past rows show the date without a time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TransactionTable(
              transactions: [
                TransactionItem(
                  id: 'e1',
                  type: TransactionType.gave,
                  amount: 120,
                  date: DateTime(2026, 1, 5),
                  runningBalance: 120,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('5 Jan 26'), findsOneWidget);
  });
}
