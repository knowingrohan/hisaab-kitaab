import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';
import 'package:hisaab_kitaab/features/import/import_plan.dart';

class ImportRepository {
  const ImportRepository(this._client);

  final SupabaseClient _client;

  // Keep requests below PostgREST's configured limit of 1,000 rows.
  static const _pageSize = 500;

  /// Keys (see [importKey]) of every active resident, to skip existing flats.
  Future<Set<String>> fetchExistingKeys() async {
    final keys = <String>{};
    for (var offset = 0; ; offset += _pageSize) {
      final page = await _client
          .from(SupabaseTables.customers)
          .select('id, society_id, flat_number')
          .eq('is_active', true)
          .order('id')
          .range(offset, offset + _pageSize - 1);
      keys.addAll(
        page.map(
          (row) => importKey(
            row['society_id'] as String,
            row['flat_number'] as String,
          ),
        ),
      );
      if (page.length < _pageSize) return keys;
    }
  }

  Future<({int added, int skipped})> importResidents(
    List<ImportRow> rows,
  ) async {
    final result = await _client.rpc<List<dynamic>>(
      SupabaseRpc.importResidents,
      params: {
        'p_rows': [for (final row in rows) row.toJson()],
      },
    );
    final counts = result.single as Map<String, dynamic>;
    return (added: counts['added'] as int, skipped: counts['skipped'] as int);
  }
}

final importRepositoryProvider = Provider<ImportRepository>((ref) {
  return ImportRepository(Supabase.instance.client);
});
