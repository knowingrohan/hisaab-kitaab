import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/customer_card.dart';

Future<void> _pump(WidgetTester tester, String? createdByName) =>
    tester.pumpWidget(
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
                balance: 0,
                totalGave: 0,
                totalGot: 0,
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
}
