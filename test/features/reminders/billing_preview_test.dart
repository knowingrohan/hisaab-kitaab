import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/repositories/billing_repository.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/features/reminders/presentation/overdue_reminders_screen.dart';
import 'package:hisaab_kitaab/features/reminders/providers/reminder_providers.dart';

CustomerWithBalance resident(String id, int balance, {String? phone}) {
  return CustomerWithBalance(
    customer: Customer(
      id: id,
      name: 'Resident $id',
      flatNumber: 'A-$id',
      societyId: 'palm',
      societyName: 'Palm Court',
      phone: phone,
      isActive: true,
      createdAt: DateTime(2026),
    ),
    balance: balance,
    totalGave: balance,
    totalGot: 0,
  );
}

final overdue = [
  resident('1', 600, phone: '919876543210'),
  resident('2', 300),
  resident('3', 250, phone: '919876543211'),
];

class FakeBillingRepository implements BillingRepository {
  final calls = <({String requestId, String? societyId, String? customerId})>[];
  final result = Completer<String>();

  @override
  Future<String> start({
    required String requestId,
    String? societyId,
    String? customerId,
  }) {
    calls.add((
      requestId: requestId,
      societyId: societyId,
      customerId: customerId,
    ));
    return result.future;
  }

  @override
  Stream<List<BillStatusRow>> watchBatch(String batchId) =>
      Stream.value(const []);

  @override
  Future<int> retryFailed(String batchId) async => 0;
}

Future<FakeBillingRepository> openOverdue(
  WidgetTester tester,
  UserRole role,
) async {
  final repository = FakeBillingRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentRoleProvider.overrideWithValue(role),
        billingRepositoryProvider.overrideWithValue(repository),
        overdueCustomersProvider.overrideWithValue(AsyncValue.data(overdue)),
        appConfigProvider.overrideWith((_) => Stream.value(null)),
      ],
      child: const MaterialApp(home: OverdueRemindersScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  test('preview counts residents with a phone and their total', () {
    final preview = billingPreview(overdue);

    expect(preview.count, 2);
    expect(preview.total, 850);
    expect(preview.noPhone, 1);
  });

  testWidgets('a quick second Confirm starts billing only once', (
    tester,
  ) async {
    final repository = await openOverdue(
      tester,
      const AdminRole(isDeveloper: false),
    );
    expect(find.text('1 have no phone number (skipped)'), findsOneWidget);

    await tester.tap(find.text('Send bill + payment link to 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('₹850 in total'), findsOneWidget);

    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
    await tester.pump();

    expect(repository.calls, hasLength(1));
    expect(repository.calls.single.societyId, isNull);

    repository.result.complete('batch-1');
    await tester.pumpAndSettle();
    expect(find.text('Bill results'), findsOneWidget);
  });

  testWidgets('staff bill their own society', (tester) async {
    final repository = await openOverdue(
      tester,
      const StaffRole({'send_bills': true, 'view_entries': true}, societyId: 'palm'),
    );

    await tester.tap(find.text('Send bill + payment link to 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pump();

    expect(repository.calls.single.societyId, 'palm');
  });

  testWidgets('billing permission alone cannot expose statements', (tester) async {
    await openOverdue(tester, const StaffRole({'send_bills': true}, societyId: 'palm'));
    expect(find.textContaining('Send bill'), findsNothing);
  });

  testWidgets('staff without send_bills see no send button', (tester) async {
    await openOverdue(tester, const StaffRole({}, societyId: 'palm'));

    expect(find.textContaining('Send bill'), findsNothing);
  });
}
