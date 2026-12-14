import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';

/// What one tap on "Send bill" will do, from the overdue list on screen.
/// The server re-reads balances and may skip more (billed in the last 24 hours).
class BillingPreview {
  const BillingPreview({
    required this.count,
    required this.total,
    required this.noPhone,
  });

  final int count;
  final int total;
  final int noPhone;
}

BillingPreview billingPreview(List<CustomerWithBalance> overdue) {
  final withPhone = overdue.where((c) => c.phone?.trim().isNotEmpty ?? false);
  return BillingPreview(
    count: withPhone.length,
    total: withPhone.fold(0, (sum, c) => sum + c.balance),
    noPhone: overdue.length - withPhone.length,
  );
}

/// Admins bill every society; staff need ledger access, billing permission and a society.
bool canSendBills(UserRole? role) => switch (role) {
  AdminRole() => true,
  StaffRole(:final societyId) =>
    role.can('send_bills') && role.can('view_entries') && societyId != null,
  _ => false,
};

class BillStatusRow {
  const BillStatusRow({
    required this.customerId,
    required this.amount,
    required this.status,
    this.failureReason,
  });

  factory BillStatusRow.fromJson(Map<String, dynamic> json) => BillStatusRow(
    customerId: json['customer_id'] as String,
    amount: json['amount'] as int,
    status: json['status'] as String,
    failureReason: json['failure_reason'] as String?,
  );

  final String customerId;
  final int amount;

  /// queued | sending | sent_whatsapp | sent_sms | failed | skipped
  final String status;
  final String? failureReason;
}

/// Random UUID v4 for `client_request_id`.
String newRequestId() {
  final random = Random.secure();
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class BillingRepository {
  const BillingRepository(this._client);

  final SupabaseClient _client;

  /// Starts a batch. The same [requestId] always returns the same batch, so a
  /// retry after a network error never bills twice.
  Future<String> start({
    required String requestId,
    String? societyId,
    String? customerId,
  }) async {
    final batchId = await _client.rpc<String>(
      SupabaseRpc.startBillBatch,
      params: {
        'p_client_request_id': requestId,
        'p_society': societyId,
        'p_customer': customerId,
      },
    );
    return batchId;
  }

  Stream<List<BillStatusRow>> watchBatch(String batchId) => _client
      .from(SupabaseTables.bills)
      .stream(primaryKey: ['id'])
      .eq('batch_id', batchId)
      .map((rows) => rows.map(BillStatusRow.fromJson).toList());

  Future<int> retryFailed(String batchId) => _client.rpc<int>(
    SupabaseRpc.retryFailedBills,
    params: {'p_batch': batchId},
  );
}

final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return BillingRepository(Supabase.instance.client);
});

final batchBillsProvider = StreamProvider.autoDispose
    .family<List<BillStatusRow>, String>((ref, batchId) {
      return ref.watch(billingRepositoryProvider).watchBatch(batchId);
    });
