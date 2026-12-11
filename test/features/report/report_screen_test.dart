import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/report_row.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/report_repository.dart';
import 'package:hisaab_kitaab/core/repositories/society_repository.dart';
import 'package:hisaab_kitaab/features/report/presentation/report_screen.dart';

class FakeReportRepository implements ReportRepository {
  final calls = <({DateTime from, DateTime to, String? societyId})>[];

  @override
  Future<List<ReportRow>> fetch(
    DateTime from,
    DateTime to,
    String? societyId,
  ) async {
    calls.add((from: from, to: to, societyId: societyId));
    return [
      ReportRow(
        kind: 'entry',
        name: 'Amy',
        flatNumber: 'B-2',
        societyName: 'Palm Court',
        amount: 500,
        onDate: to,
      ),
    ];
  }
}

void main() {
  Future<FakeReportRepository> openReport(
    WidgetTester tester,
    UserRole role,
  ) async {
    final repository = FakeReportRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentRoleProvider.overrideWithValue(role),
          reportRepositoryProvider.overrideWithValue(repository),
          societiesProvider.overrideWith(
            (_) => Stream.value(const [
              Society(id: 'palm', name: 'Palm Court', sortOrder: 0),
            ]),
          ),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('admin report starts this month and can filter by society', (
    tester,
  ) async {
    final repository = await openReport(
      tester,
      const AdminRole(isDeveloper: false),
    );
    final today = DateUtils.dateOnly(DateTime.now());
    expect(repository.calls.single, (
      from: DateTime(today.year, today.month),
      to: today,
      societyId: null,
    ));
    expect(find.text('Amy'), findsOneWidget);
    expect(find.text('Export PDF'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Palm Court').last);
    await tester.pumpAndSettle();
    expect(repository.calls.last.societyId, 'palm');
  });

  testWidgets('staff report is fixed to their assigned society', (
    tester,
  ) async {
    final repository = await openReport(
      tester,
      const StaffRole({}, societyId: 'palm'),
    );
    expect(repository.calls.single.societyId, 'palm');
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.text('Palm Court'), findsOneWidget);
  });

  testWidgets('staff without a society do not request a report', (
    tester,
  ) async {
    final repository = await openReport(tester, const StaffRole({}));
    expect(repository.calls, isEmpty);
    expect(find.text('You do not have an assigned society.'), findsOneWidget);
    expect(find.text('Export CSV'), findsNothing);
  });
}
