import 'package:intl/intl.dart';

final _rupees = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _indian = NumberFormat.decimalPattern('en_IN');

/// ₹1,25,000
String formatRupees(int v) => _rupees.format(v);

/// 1,25,000 (used in reminder placeholders, L-6)
String formatIndianNumber(int v) => _indian.format(v);

/// Strips ₹, commas and spaces. Returns null if empty or not whole digits.
int? parseRupees(String input) {
  final s = input.replaceAll(RegExp(r'[₹,\s]'), '');
  if (s.isEmpty || !RegExp(r'^\d{1,9}$').hasMatch(s)) return null;
  return int.parse(s);
}
