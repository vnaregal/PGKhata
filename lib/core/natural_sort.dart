final _runs = RegExp(r'\d+|\D+');

/// Natural order: 20, 101, G-2, G-10. Digit runs compare numerically,
/// text runs case-insensitively.
int compareNatural(String a, String b) {
  final ra = _runs.allMatches(a).map((m) => m[0]!).toList();
  final rb = _runs.allMatches(b).map((m) => m[0]!).toList();
  for (var i = 0; i < ra.length && i < rb.length; i++) {
    final x = ra[i], y = rb[i];
    final xd = _isDigits(x), yd = _isDigits(y);
    int c;
    if (xd && yd) {
      c = BigInt.parse(x).compareTo(BigInt.parse(y));
      if (c == 0) c = x.length.compareTo(y.length);
    } else if (xd != yd) {
      c = xd ? -1 : 1; // numbers before letters
    } else {
      c = x.toLowerCase().compareTo(y.toLowerCase());
    }
    if (c != 0) return c;
  }
  final c = ra.length.compareTo(rb.length);
  return c != 0 ? c : a.compareTo(b);
}

bool _isDigits(String s) => s.codeUnitAt(0) >= 48 && s.codeUnitAt(0) <= 57;
