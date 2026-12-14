import 'package:async/async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/models/transaction_item.dart';
import 'package:hisaab_kitaab/core/supabase/ledger_pages.dart';
import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';

class TransactionRepository {
  const TransactionRepository(this._client);
  final SupabaseClient _client;

  /// Merges entries + payments into a single timeline sorted by date (newest first)
  /// with running balance computed oldest-to-newest.
  Stream<List<TransactionItem>> watchForCustomer(String customerId) {
    final entriesStream = _client
        .from(SupabaseTables.entries)
        .stream(primaryKey: ['id'])
        .eq('customer_id', customerId);
    final paymentsStream = _client
        .from(SupabaseTables.payments)
        .stream(primaryKey: ['id'])
        .eq('customer_id', customerId);
    return StreamGroup.merge([
      entriesStream,
      paymentsStream,
    ]).asyncMap((_) => _buildTimeline(customerId));
  }

  Future<List<TransactionItem>> getForCustomer(String customerId) =>
      _buildTimeline(customerId);

  Future<List<TransactionItem>> _buildTimeline(String customerId) async {
    Future<List<Map<String, dynamic>>> load(String table) => ledgerPages(
      (first, last) => _client
          .from(table)
          .select()
          .eq('customer_id', customerId)
          .order('id')
          .range(first, last)
          .count(CountOption.exact),
    );

    final entries = (await load(SupabaseTables.entries)).map(AppEntry.fromJson);
    final payments = (await load(
      SupabaseTables.payments,
    )).map(AppPayment.fromJson);

    // Build raw list sorted oldest-first for running balance computation
    final raw =
        <
          ({
            String id,
            TransactionType type,
            int amount,
            DateTime date,
            DateTime createdAt,
            String? description,
            int editCount,
          })
        >[];

    for (final e in entries) {
      raw.add((
        id: e.id,
        type: TransactionType.gave,
        amount: e.totalAmount,
        date: e.entryDate,
        createdAt: e.createdAt,
        description: e.description,
        editCount: e.editCount,
      ));
    }
    for (final p in payments) {
      raw.add((
        id: p.id,
        type: TransactionType.got,
        amount: p.amount,
        date: p.paymentDate,
        createdAt: p.createdAt,
        description: p.notes,
        editCount: 0,
      ));
    }

    raw.sort((a, b) {
      final day = a.date.compareTo(b.date);
      if (day != 0) return day;
      final time = a.createdAt.compareTo(b.createdAt);
      if (time != 0) return time;
      final kind = a.type.index.compareTo(b.type.index);
      return kind != 0 ? kind : a.id.compareTo(b.id);
    });

    int running = 0;
    final items = raw.map((r) {
      running += r.type == TransactionType.gave ? r.amount : -r.amount;
      return TransactionItem(
        id: r.id,
        type: r.type,
        amount: r.amount,
        date: r.date,
        description: r.description,
        runningBalance: running,
        editCount: r.editCount,
      );
    }).toList();

    return items.reversed.toList(); // newest first for display
  }
}

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(Supabase.instance.client);
});
