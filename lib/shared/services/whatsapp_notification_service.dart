import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Calls the `notify-transaction` Edge Function to send a WhatsApp message to
/// the customer after an entry or payment is recorded.
///
/// This is fire-and-forget — the transaction is already saved before this runs.
/// Errors surface as a SnackBar on [messenger]; they never block the save flow.
Future<void> sendTransactionNotification({
  required ScaffoldMessengerState messenger,
  required String customerId,
  required String transactionType, // 'entry' or 'payment'
  required int amount,
  required DateTime date,
}) async {
  try {
    final res = await Supabase.instance.client.functions.invoke(
      'notify-transaction',
      body: {
        'customer_id': customerId,
        'transaction_type': transactionType,
        'amount': amount,
        'date': date.toIso8601String().substring(0, 10),
      },
    );

    final data = res.data;
    if (data is Map<String, dynamic>) {
      final error = data['error'] as String?;
      if (error != null) {
        final message = _errorMessage(error);
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    }
  } on FunctionException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('WhatsApp notification failed: ${e.details}')),
    );
  } on Exception {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Transaction saved. WhatsApp notification failed.'),
      ),
    );
  }
}

String _errorMessage(String code) {
  return switch (code) {
    'NO_PHONE' =>
      'No phone number saved for this customer. WhatsApp not sent.',
    'INVALID_PHONE' =>
      'Customer phone number is invalid. WhatsApp not sent.',
    'CUSTOMER_NOT_FOUND' =>
      'Could not find customer record. WhatsApp not sent.',
    _ => 'Transaction saved. WhatsApp notification failed.',
  };
}
