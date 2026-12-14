import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/transaction_item.dart';
import 'package:hisaab_kitaab/core/supabase/ledger_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('short server pages do not truncate a ledger over 1000 rows', () async {
    final rows = List<Map<String, dynamic>>.generate(1001, (i) => {'id': i});
    final result = await ledgerPages(
      (first, last) async => PostgrestResponse(
        data: rows.skip(first).take(200).toList(),
        count: rows.length,
      ),
    );
    expect(result, rows);
  });

  test('an incomplete page cannot produce a partial balance', () async {
    await expectLater(
      ledgerPages(
        (first, last) async => const PostgrestResponse(data: [], count: 1),
      ),
      throwsStateError,
    );
  });

  test('gateway payments have no staff creator', () {
    final payment = AppPayment.fromJson({
      'id': 'payment',
      'customer_id': 'customer',
      'amount': 200,
      'mode': 'online',
      'source': 'gateway',
      'payment_date': '2026-12-01',
      'created_at': '2026-12-01T12:34:00Z',
      'created_by': null,
    });
    expect(payment.createdBy, isNull);
    expect(payment.amount, 200);
  });
}
