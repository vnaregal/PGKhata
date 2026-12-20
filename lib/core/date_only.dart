import 'package:meta/meta.dart';

import 'month_key.dart';

const _shortMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A calendar date with no time zone, stored as "YYYY-MM-DD".
@immutable
class DateOnly implements Comparable<DateOnly> {
  const DateOnly(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static final _re = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Throws [FormatException] if not YYYY-MM-DD or not a real date.
  factory DateOnly.parse(String s) {
    final m = _re.firstMatch(s);
    if (m == null) throw FormatException('Not a YYYY-MM-DD date: $s');
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    final check = DateTime.utc(y, mo, d);
    if (mo < 1 || mo > 12 || check.year != y || check.month != mo || check.day != d) {
      throw FormatException('Invalid date: $s');
    }
    return DateOnly(y, mo, d);
  }

  static DateOnly? tryParse(String? s) {
    if (s == null) return null;
    try {
      return DateOnly.parse(s);
    } on FormatException {
      return null;
    }
  }

  /// Uses the local date parts of [d].
  factory DateOnly.fromDateTime(DateTime d) => DateOnly(d.year, d.month, d.day);

  DateTime get _utc => DateTime.utc(year, month, day);

  /// Local midnight of this date (for date pickers).
  DateTime toDateTime() => DateTime(year, month, day);

  MonthKey get monthKey => MonthKey(year, month);

  /// Whole days from [other] to this. UTC-based, so DST-safe.
  int daysSince(DateOnly other) => _utc.difference(other._utc).inDays;

  DateOnly addDays(int n) => DateOnly.fromDateTime(_utc.add(Duration(days: n)));

  String toIso() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  /// "05 Dec 2026"
  String toDisplay() => '${day.toString().padLeft(2, '0')} ${_shortMonths[month - 1]} $year';

  int get _ord => year * 10000 + month * 100 + day;

  @override
  int compareTo(DateOnly other) => _ord.compareTo(other._ord);
  bool operator <(DateOnly o) => _ord < o._ord;
  bool operator <=(DateOnly o) => _ord <= o._ord;
  bool operator >(DateOnly o) => _ord > o._ord;
  bool operator >=(DateOnly o) => _ord >= o._ord;

  @override
  bool operator ==(Object other) => other is DateOnly && other._ord == _ord;
  @override
  int get hashCode => _ord.hashCode;
  @override
  String toString() => toIso();
}
