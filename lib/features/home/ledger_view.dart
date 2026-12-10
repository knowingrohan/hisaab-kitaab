import 'package:hisaab_kitaab/core/models/customer.dart';

enum LedgerFilter { all, youllGive, youllGet, settled }

enum LedgerSort { recent, highest, least, name, oldest }

List<CustomerWithBalance> applyLedgerView(
  List<CustomerWithBalance> rows, {
  required LedgerFilter filter,
  required LedgerSort sort,
  String query = '',
}) {
  final search = query.trim().toLowerCase();
  final visible = rows.where((row) {
    final matchesBalance = switch (filter) {
      LedgerFilter.all => true,
      LedgerFilter.youllGive => row.balance < 0,
      LedgerFilter.youllGet => row.balance > 0,
      LedgerFilter.settled => row.balance == 0,
    };
    return matchesBalance &&
        (search.isEmpty ||
            row.name.toLowerCase().contains(search) ||
            row.flatNumber.toLowerCase().contains(search) ||
            (row.phone?.contains(search) ?? false));
  }).toList();

  visible.sort((a, b) {
    final order = switch (sort) {
      LedgerSort.recent => _compareActivity(
        a.lastActivity,
        b.lastActivity,
        newestFirst: true,
      ),
      LedgerSort.highest => b.balance.compareTo(a.balance),
      LedgerSort.least => a.balance.compareTo(b.balance),
      LedgerSort.name => 0,
      LedgerSort.oldest => _compareActivity(
        a.lastActivity,
        b.lastActivity,
        newestFirst: false,
      ),
    };
    if (order != 0) return order;
    final nameOrder = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return nameOrder != 0 ? nameOrder : a.id.compareTo(b.id);
  });
  return visible;
}

int _compareActivity(DateTime? a, DateTime? b, {required bool newestFirst}) {
  if (a == null) return b == null ? 0 : 1;
  if (b == null) return -1;
  return newestFirst ? b.compareTo(a) : a.compareTo(b);
}

({int youllGet, int youllGive}) ledgerTotals(List<CustomerWithBalance> rows) {
  var youllGet = 0;
  var youllGive = 0;
  for (final row in rows) {
    if (row.balance > 0) {
      youllGet += row.balance;
    } else {
      youllGive -= row.balance;
    }
  }
  return (youllGet: youllGet, youllGive: youllGive);
}

String balanceLabel(int balance) => switch (balance) {
  > 0 => "You'll Get",
  < 0 => "You'll Give",
  _ => 'Settled',
};
