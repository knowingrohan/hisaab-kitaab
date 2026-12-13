import 'package:flutter/services.dart';

final _amountText = RegExp(r'^\d*\.?\d*$');

/// Rejects any edit that would put something other than a number in an amount
/// field. A decimal point is let through on purpose: dropping it would turn
/// "150.50" into 15050, while keeping it makes the whole-rupee check on save
/// refuse the amount.
final amountInputFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      _amountText.hasMatch(newValue.text) ? newValue : oldValue,
);
