/// Returns the 10-digit Indian mobile number, or null.
///
/// Accepts "+91 98450 12345", "098450 12345", "9845012345".
String? normalizeIndianMobile(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
}

/// "+91 98450 12345" for display.
String formatIndianMobile(String phone) {
  final d = phone.replaceAll(RegExp(r'\D'), '');
  final ten = d.length >= 10 ? d.substring(d.length - 10) : d;
  if (ten.length != 10) return phone;
  return '+91 ${ten.substring(0, 5)} ${ten.substring(5)}';
}
