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
