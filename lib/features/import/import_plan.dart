import 'package:hisaab_kitaab/core/utils/phone.dart';

class ImportRow {
  const ImportRow({
    required this.societyId,
    required this.societyName,
    required this.flat,
    required this.name,
    required this.balance,
    this.phone,
  });

  final String societyId;
  final String societyName;
  final String flat;
  final String name;
  final String? phone;

  /// Positive: the resident owes us. Negative: we owe the resident.
  final int balance;

  Map<String, Object?> toJson() => {
    'society_id': societyId,
    'flat': flat,
    'name': name,
    'phone': phone,
    'balance': balance,
  };
}

class SkippedRow {
  const SkippedRow({required this.line, required this.reason});

  /// Line number in the file, counting the header as line 1.
  final int line;
  final String reason;
}

class ImportPlan {
  const ImportPlan({
    required this.toAdd,
    required this.skipped,
    required this.unknownSocieties,
    required this.totalToGet,
    required this.totalToGive,
  });

  final List<ImportRow> toAdd;
  final List<SkippedRow> skipped;
  final Set<String> unknownSocieties;
  final int totalToGet;
  final int totalToGive;
}

String importKey(String societyId, String flat) =>
    '$societyId|${flat.trim().toLowerCase()}';

final _wholeRupees = RegExp(r'^-?\d+$');
final _decimal = RegExp(r'^-?\d*\.\d+$');
final _balanceNoise = RegExp(r'[\s,₹]');

ImportPlan buildImportPlan(
  List<Map<String, String>> rows, {
  required Map<String, String> societyIdsByLowerName,
  required Set<String> existingKeys,
}) {
  final toAdd = <ImportRow>[];
  final skipped = <SkippedRow>[];
  final unknownByLower = <String, String>{};
  final seenKeys = <String>{};

  for (final (index, row) in rows.indexed) {
    if (row.values.every((v) => v.trim().isEmpty)) continue;
    final line = index + 2;
    final result = _checkRow(row, societyIdsByLowerName);
    switch (result) {
      case _Skip(:final reason, :final unknownSociety):
        if (unknownSociety != null) {
          unknownByLower.putIfAbsent(
            unknownSociety.toLowerCase(),
            () => unknownSociety,
          );
        }
        skipped.add(SkippedRow(line: line, reason: reason));
      case _Add(:final importRow):
        final key = importKey(importRow.societyId, importRow.flat);
        if (existingKeys.contains(key)) {
          skipped.add(SkippedRow(line: line, reason: 'Already exists'));
        } else if (!seenKeys.add(key)) {
          skipped.add(SkippedRow(line: line, reason: 'Duplicate in file'));
        } else {
          toAdd.add(importRow);
        }
    }
  }

  return ImportPlan(
    toAdd: List.unmodifiable(toAdd),
    skipped: List.unmodifiable(skipped),
    unknownSocieties: Set.unmodifiable(unknownByLower.values),
    totalToGet: toAdd.fold(
      0,
      (sum, r) => r.balance > 0 ? sum + r.balance : sum,
    ),
    totalToGive: toAdd.fold(
      0,
      (sum, r) => r.balance < 0 ? sum - r.balance : sum,
    ),
  );
}

sealed class _RowCheck {
  const _RowCheck();
}

final class _Skip extends _RowCheck {
  const _Skip(this.reason, {this.unknownSociety});
  final String reason;
  final String? unknownSociety;
}

final class _Add extends _RowCheck {
  const _Add(this.importRow);
  final ImportRow importRow;
}

_RowCheck _checkRow(Map<String, String> row, Map<String, String> societyIds) {
  final society = (row['society'] ?? '').trim();
  if (society.isEmpty) return const _Skip('Society is missing');
  final societyId = societyIds[society.toLowerCase()];
  if (societyId == null) {
    return _Skip("Unknown society '$society'", unknownSociety: society);
  }

  final flat = (row['flat'] ?? '').trim();
  if (flat.isEmpty) return const _Skip('Flat is missing');

  final rawPhone = (row['phone'] ?? '').trim();
  final phone = rawPhone.isEmpty ? null : normalizeIndianPhone(rawPhone);
  if (rawPhone.isNotEmpty && phone == null) {
    return _Skip("Phone '$rawPhone' is not an Indian mobile");
  }

  final rawBalance = (row['balance'] ?? '').replaceAll(_balanceNoise, '');
  if (_decimal.hasMatch(rawBalance)) {
    return const _Skip('Balance must be whole rupees');
  }
  if (rawBalance.isNotEmpty && !_wholeRupees.hasMatch(rawBalance)) {
    return _Skip("Balance '${row['balance']!.trim()}' is not a number");
  }

  final name = (row['name'] ?? '').trim();
  return _Add(
    ImportRow(
      societyId: societyId,
      societyName: society,
      flat: flat,
      name: name.isEmpty ? flat : name,
      phone: phone,
      balance: rawBalance.isEmpty ? 0 : int.parse(rawBalance),
    ),
  );
}
