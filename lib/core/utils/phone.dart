/// Normalises an Indian mobile number to 12 digits (`91` + 10 digits),
/// or returns null. Mirrors the SQL `normalize_phone`.
String? normalizeIndianPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (digits.length == 10) digits = '91$digits';
  return RegExp(r'^91[6-9]\d{9}$').hasMatch(digits) ? digits : null;
}

/// Formats an Indian mobile number as `+91 98765 43210`. Anything that isn't
/// one is returned unchanged.
String formatIndianPhone(String raw) {
  final digits = normalizeIndianPhone(raw);
  if (digits == null) return raw;
  return '+91 ${digits.substring(2, 7)} ${digits.substring(7)}';
}
