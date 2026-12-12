import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/repositories/billing_repository.dart';
import 'package:hisaab_kitaab/core/repositories/customer_repository.dart';
import 'package:hisaab_kitaab/core/config/feature_flags.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';

/// Confirm, start the batch on the server, then show live results.
/// [societyId] null with no [customerId] bills every society (admins only).
Future<void> confirmAndSendBills(
  BuildContext context, {
  required BillingPreview preview,
  String? societyId,
  String? customerId,
}) async {
  final batchId = await showDialog<String>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => _ConfirmBillDialog(
      preview: preview,
      societyId: societyId,
      customerId: customerId,
    ),
  );
  if (batchId == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BillResultsSheet(batchId: batchId),
  );
}

class _ConfirmBillDialog extends ConsumerStatefulWidget {
  const _ConfirmBillDialog({
    required this.preview,
    this.societyId,
    this.customerId,
  });

  final BillingPreview preview;
  final String? societyId;
  final String? customerId;

  @override
  ConsumerState<_ConfirmBillDialog> createState() => _ConfirmBillDialogState();
}

class _ConfirmBillDialogState extends ConsumerState<_ConfirmBillDialog> {
  // One id per dialog: a retry after an error reuses it, so the server
  // returns the same batch instead of billing twice.
  final _requestId = newRequestId();
  bool _isSending = false;
  String? _error;

  Future<void> _confirm() async {
    if (_isSending) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      final batchId = await ref
          .read(billingRepositoryProvider)
          .start(
            requestId: _requestId,
            societyId: widget.societyId,
            customerId: widget.customerId,
          );
      if (mounted) Navigator.of(context).pop(batchId);
    } on PostgrestException catch (e) {
      _fail(
        e.code == '42501'
            ? 'You are not allowed to send bills here.'
            : 'Could not start billing: ${e.message}',
      );
    } on Exception {
      _fail('Could not start billing. Check your internet and try again.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.preview;
    final who = p.count == 1 ? '1 resident' : '${p.count} residents';
    return AlertDialog(
      title: const Text('Send bills?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bill + payment link to $who, ₹${p.total} in total.\n'
            'Residents billed in the last 24 hours are skipped.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.gaveRed)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSending ? null : _confirm,
          child: _isSending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_error == null ? 'Confirm' : 'Try again'),
        ),
      ],
    );
  }
}

/// Live counts for one batch: sent by WhatsApp, by SMS, failed (with reasons)
/// and skipped, plus Retry failed.
class BillResultsSheet extends ConsumerStatefulWidget {
  const BillResultsSheet({super.key, required this.batchId});

  final String batchId;

  @override
  ConsumerState<BillResultsSheet> createState() => _BillResultsSheetState();
}

class _BillResultsSheetState extends ConsumerState<BillResultsSheet> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    setState(() => _isRetrying = true);
    try {
      await ref.read(billingRepositoryProvider).retryFailed(widget.batchId);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not retry. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRetrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final billsAsync = ref.watch(batchBillsProvider(widget.batchId));
    final names = {
      for (final c
          in ref.watch(customersWithBalanceProvider).valueOrNull ??
              const <CustomerWithBalance>[])
        c.id: '${c.name} (${c.flatNumber})',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: billsAsync.when(
        loading: () => const SizedBox(
          height: 120,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Text('Could not load results: $e'),
        data: (bills) => _results(bills, names),
      ),
    );
  }

  Widget _results(List<BillStatusRow> bills, Map<String, String> names) {
    int count(Set<String> statuses) =>
        bills.where((b) => statuses.contains(b.status)).length;
    final failed = bills.where((b) => b.status == 'failed').toList();
    final skipped = bills.where((b) => b.status == 'skipped').toList();
    final pending = count({'queued', 'sending'});
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Bill results',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          pending > 0
              ? 'Sending $pending… you can close the app.'
              : bills.isEmpty
              ? 'Nobody was due a bill.'
              : 'Done.',
          style: const TextStyle(color: AppColors.textSub),
        ),
        const SizedBox(height: 16),
        _CountRow(
          'Sent by WhatsApp',
          count({'sent_whatsapp'}),
          AppColors.gotGreen,
        ),
        if (kSmsEnabled)
          _CountRow('Sent by SMS', count({'sent_sms'}), AppColors.gotGreen),
        _CountRow('Failed', failed.length, AppColors.gaveRed),
        _CountRow('Skipped', skipped.length, AppColors.textMuted),
        if (failed.isNotEmpty || skipped.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final b in [...failed, ...skipped])
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(names[b.customerId] ?? 'Resident'),
                    subtitle: Text(b.failureReason ?? b.status),
                    trailing: Text('₹${b.amount}'),
                  ),
              ],
            ),
          ),
        if (failed.isNotEmpty) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isRetrying ? null : _retry,
            icon: const Icon(Icons.refresh),
            label: Text('Retry failed (${failed.length})'),
          ),
        ],
      ],
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            '$count',
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}
