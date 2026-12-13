import 'package:intl/intl.dart';

final _indianNumber = NumberFormat.decimalPattern('en_IN');

/// Whole rupees with Indian grouping, e.g. ₹1,24,500.
String formatRupees(int amount) => '₹${_indianNumber.format(amount)}';
