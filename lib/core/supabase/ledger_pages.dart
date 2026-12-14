import 'package:supabase_flutter/supabase_flutter.dart';

/// Queries must use a stable order with a unique final column. Count avoids
/// silently truncating totals when the server caps a page below its requested size.
Future<List<Map<String, dynamic>>> ledgerPages(
  Future<PostgrestResponse<List<Map<String, dynamic>>>> Function(
    int first,
    int last,
  )
  fetch,
) async {
  final rows = <Map<String, dynamic>>[];
  const pageSize = 500;
  while (true) {
    final page = await fetch(rows.length, rows.length + pageSize - 1);
    rows.addAll(page.data);
    if (rows.length >= page.count) return rows;
    if (page.data.isEmpty) throw StateError('Incomplete ledger response');
  }
}
