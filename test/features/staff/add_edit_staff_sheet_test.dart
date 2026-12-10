import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/society_repository.dart';
import 'package:hisaab_kitaab/core/repositories/staff_repository.dart';
import 'package:hisaab_kitaab/features/staff/presentation/widgets/add_edit_staff_sheet.dart';

class _FakeStaffRepo implements StaffRepository {
  int addCalls = 0;
  Object? addError;
  String? lastPhone;

  @override
  Future<void> add({
    required String name,
    required String phone,
    Map<String, bool>? permissions,
    String? societyId,
  }) async {
    addCalls++;
    lastPhone = phone;
    if (addError != null) throw addError!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeStaffRepo repo;

  Future<void> pump(WidgetTester tester) async {
    repo = _FakeStaffRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          staffRepositoryProvider.overrideWithValue(repo),
          societiesProvider.overrideWith(
            (ref) => Stream.value(
              const [Society(id: 's1', name: 'Palm Court', sortOrder: 0)],
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AddEditStaffSheet())),
      ),
    );
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.text('Add Staff Member').last;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  testWidgets('bad phone shows error and never calls the repository', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Full Name'), 'Ravi');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '12345');
    await save(tester);

    expect(find.text('Enter a 10-digit mobile number'), findsOneWidget);
    expect(repo.addCalls, 0);
  });

  testWidgets('missing society shows error and never calls the repository', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Full Name'), 'Ravi');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone'),
      '9876543210',
    );
    await save(tester);

    expect(find.text('Choose a society'), findsOneWidget);
    expect(repo.addCalls, 0);
  });

  testWidgets('shows the repository error message when add fails', (
    tester,
  ) async {
    await pump(tester);
    repo.addError = const StaffException('This number is already added');
    await tester.enterText(find.widgetWithText(TextFormField, 'Full Name'), 'Ravi');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone'),
      '9876543210',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Palm Court').last);
    await tester.pumpAndSettle();
    await save(tester);

    expect(find.text('This number is already added'), findsOneWidget);
  });
}
