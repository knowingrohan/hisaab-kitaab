import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';

void main() {
  test('normalises +91 with spaces', () {
    expect(normalizeIndianPhone('+91 98765 43210'), '919876543210');
  });
  test('normalises leading 0', () {
    expect(normalizeIndianPhone('09876543210'), '919876543210');
  });
  test('normalises 10 digits', () {
    expect(normalizeIndianPhone('9876543210'), '919876543210');
  });
  test('keeps 12 digits', () {
    expect(normalizeIndianPhone('919876543210'), '919876543210');
  });
  test('rejects short', () {
    expect(normalizeIndianPhone('12345'), isNull);
  });
  test('rejects non-Indian', () {
    expect(normalizeIndianPhone('+1 4155550100'), isNull);
  });
  test('formats normalised number for display', () {
    expect(formatIndianPhone('919876543210'), '+91 98765 43210');
  });
  test('formats an unnormalised number for display', () {
    expect(formatIndianPhone('98765 43210'), '+91 98765 43210');
  });
  test('leaves a number it cannot normalise unchanged', () {
    expect(formatIndianPhone('12345'), '12345');
  });
}
