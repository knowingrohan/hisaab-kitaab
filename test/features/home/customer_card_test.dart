import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/customer_card.dart';

Future<void> _pump(
  WidgetTester tester,
  String? createdByName, {
  int balance = 0,
  int totalGave = 0,
  int totalGot = 0,
}) => tester.pumpWidget(
  ProviderScope(
    overrides: [currentRoleProvider.overrideWithValue(null)],
    child: MaterialApp(
      home: Scaffold(
        body: CustomerCard(
          customer: CustomerWithBalance(
            customer: Customer(
              id: 'c1',
              name: 'Amy',
              flatNumber: 'B-2',
              societyId: 's1',
              societyName: 'Green Park',
              isActive: true,
              createdAt: DateTime(2026),
            ),
            balance: balance,
            totalGave: totalGave,
            totalGot: totalGot,
            createdByName: createdByName,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('hides the creator line when the name is missing', (
    tester,
  ) async {
    await _pump(tester, null);
    expect(find.textContaining('Added by'), findsNothing);
  });

  testWidgets('shows who added the customer', (tester) async {
    await _pump(tester, 'Ravi');
    expect(find.text('Added by Ravi'), findsOneWidget);
  });

  testWidgets('groups amounts the Indian way', (tester) async {
    await _pump(
      tester,
      null,
      balance: -124500,
      totalGave: 100000,
      totalGot: 224500,
    );
    expect(find.text('₹1,24,500'), findsOneWidget);
    expect(find.text('₹1,00,000 billed'), findsOneWidget);
    expect(find.text('₹2,24,500 paid'), findsOneWidget);
  });
}
