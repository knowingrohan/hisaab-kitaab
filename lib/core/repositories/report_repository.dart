import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/models/report_row.dart';
import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';

class ReportRepository {
  const ReportRepository(this._client);

  final SupabaseClient _client;

  // Keep requests below PostgREST's configured limit of 1,000 rows.
  static const _pageSize = 500;
  static final _dateFormat = DateFormat('yyyy-MM-dd', 'en_US');

  Future<List<ReportRow>> fetch(
    DateTime from,
    DateTime to,
    String? societyId,
  ) async {
    final params = {
      'p_from': _dateFormat.format(from),
      'p_to': _dateFormat.format(to),
      'p_society': societyId,
    };
    final rows = <ReportRow>[];
    for (var offset = 0; ; offset += _pageSize) {
      final page = await _client
          .rpc<List<dynamic>>(SupabaseRpc.ledgerReport, params: params)
          .order('on_date')
          .order('name')
          .order('customer_id')
          .order('kind')
          .order('amount')
          .order('note')
          .range(offset, offset + _pageSize - 1);
      rows.addAll(page.cast<Map<String, dynamic>>().map(ReportRow.fromJson));
      if (page.length < _pageSize) return rows;
    }
  }
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(Supabase.instance.client);
});
