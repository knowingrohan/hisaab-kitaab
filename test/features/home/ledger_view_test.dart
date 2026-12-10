import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/features/home/ledger_view.dart';

CustomerWithBalance resident(String name, int balance, int? day, String flat) {
  return CustomerWithBalance(
    customer: Customer(
      id: name,
      name: name,
      flatNumber: flat,
      societyId: 'society',
      societyName: 'Society',
      isActive: true,
      createdAt: DateTime(2026, 12, 1),
    ),
    balance: balance,
    totalGave: balance > 0 ? balance : 0,
    totalGot: balance < 0 ? -balance : 0,
    lastActivity: day == null ? null : DateTime(2026, 12, day),
  );
}

void main() {
  final rows = [
    resident('Zed', 600, 3, 'A-1'),
    resident('amy', -100, 1, 'B-2'),
    resident('Bob', 0, 2, 'A-3'),
    resident('Cy', 250, 4, 'B-4'),
  ];

  List<int> balances({
    LedgerFilter filter = LedgerFilter.all,
    LedgerSort sort = LedgerSort.highest,
    String query = '',
  }) => applyLedgerView(
    rows,
    filter: filter,
    sort: sort,
    query: query,
  ).map((row) => row.balance).toList();

  test('totals keep dues and advances separate', () {
    expect(ledgerTotals(rows), (youllGet: 850, youllGive: 100));
  });

  test('filters each balance category', () {
    expect(balances(filter: LedgerFilter.youllGive), [-100]);
    expect(balances(filter: LedgerFilter.youllGet), [600, 250]);
    expect(balances(filter: LedgerFilter.settled), [0]);
  });

  test('sorts by signed amount in both directions without changing input', () {
    expect(balances(), [600, 250, 0, -100]);
    expect(balances(sort: LedgerSort.least), [-100, 0, 250, 600]);
    expect(rows.map((row) => row.balance), [600, -100, 0, 250]);
  });

  test('sorts names case-insensitively', () {
    expect(balances(sort: LedgerSort.name), [-100, 0, 250, 600]);
  });

  test('sorts activity both ways with residents without activity last', () {
    final inactive = resident('No activity', 0, null, 'A-5');
    List<String> names(LedgerSort sort) => applyLedgerView(
      [inactive, ...rows],
      filter: LedgerFilter.all,
      sort: sort,
    ).map((row) => row.name).toList();

    expect(names(LedgerSort.recent), [
      'Cy',
      'Zed',
      'Bob',
      'amy',
      'No activity',
    ]);
    expect(names(LedgerSort.oldest), [
      'amy',
      'Bob',
      'Zed',
      'Cy',
      'No activity',
    ]);
  });

  test('combines case-insensitive flat search with the balance filter', () {
    expect(balances(query: ' b-2 '), [-100]);
    expect(balances(query: 'b-2', filter: LedgerFilter.youllGet), isEmpty);
  });

  test('maps ledger view balances and optional activity and creator', () {
    final row = <String, dynamic>{
      'customer_id': 'resident',
      'name': 'Amy',
      'flat_number': 'B-2',
      'society_id': 'society',
      'society_name': 'Society',
      'phone': '919999900001',
      'created_at': '2026-12-01T08:30:00+00:00',
      'created_by_name': 'Staff member',
      'last_activity': '2026-12-02',
      'total_gave': 300,
      'total_got': 400,
      'balance': -100,
    };

    final mapped = CustomerWithBalance.fromBalanceRow(row);
    expect(mapped.id, 'resident');
    expect(mapped.societyName, 'Society');
    expect(mapped.balance, -100);
    expect(mapped.totalGave, 300);
    expect(mapped.totalGot, 400);
    expect(mapped.lastActivity, DateTime(2026, 12, 2));
    expect(mapped.createdByName, 'Staff member');

    final legacy = CustomerWithBalance.fromBalanceRow({
      ...row,
      'created_by_name': null,
      'last_activity': null,
    });
    expect(legacy.createdByName, isNull);
    expect(legacy.lastActivity, isNull);
  });

  test('labels advances, dues and settled residents', () {
    expect(balanceLabel(-100), "You'll Give");
    expect(balanceLabel(600), "You'll Get");
    expect(balanceLabel(0), 'Settled');
  });
}
