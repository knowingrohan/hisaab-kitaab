import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/features/import/import_parser.dart';
import 'package:hisaab_kitaab/features/import/import_plan.dart';

void main() {
  final rows = parseImportFile(
    File('test/fixtures/import_sample.csv').readAsBytesSync(),
    'import_sample.csv',
  );
  final plan = buildImportPlan(
    rows,
    societyIdsByLowerName: const {'palm court': 'palm'},
    existingKeys: const {'palm|a-6'},
  );
  String? reasonFor(int line) =>
      plan.skipped.where((s) => s.line == line).firstOrNull?.reason;

  test('adds valid rows with normalised phone, name and balance', () {
    expect(plan.toAdd.map((r) => r.flat), ['A-1', 'A-2', 'A-3']);
    final asha = plan.toAdd[0];
    expect(asha.societyId, 'palm');
    expect(asha.societyName, 'Palm Court');
    expect(asha.name, 'Asha');
    expect(asha.phone, '919876543210');
    expect(asha.balance, 1250);
    expect(plan.toAdd[1].name, 'A-2', reason: 'empty name defaults to flat');
    expect(plan.toAdd[1].phone, isNull);
    expect(plan.toAdd[1].balance, -300);
    expect(plan.toAdd[2].balance, 0, reason: 'empty balance is 0');
  });

  test('skips rows with a reason and the file line number', () {
    expect(reasonFor(5), "Unknown society 'Nowhere'");
    expect(plan.unknownSocieties, {'Nowhere'});
    expect(reasonFor(6), 'Flat is missing');
    expect(reasonFor(7), "Phone '123' is not an Indian mobile");
    expect(reasonFor(8), 'Balance must be whole rupees');
    expect(reasonFor(9), 'Already exists');
    expect(reasonFor(10), 'Duplicate in file');
    expect(plan.skipped, hasLength(6), reason: 'blank rows are ignored');
  });

  test('totals sum positive and absolute negative balances', () {
    expect(plan.totalToGet, 1250);
    expect(plan.totalToGive, 300);
  });

  test('rejects a balance that is not a number', () {
    final bad = buildImportPlan(
      [
        {'society': 'Palm Court', 'flat': 'A-1', 'balance': 'abc'},
        {'society': '', 'flat': 'A-2'},
      ],
      societyIdsByLowerName: const {'palm court': 'palm'},
      existingKeys: const {},
    );
    expect(bad.skipped.map((s) => s.reason), [
      "Balance 'abc' is not a number",
      'Society is missing',
    ]);
  });
}
