import 'package:meta/meta.dart';

import 'date_only.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// A calendar month, stored as "YYYY-MM".
@immutable
class MonthKey implements Comparable<MonthKey> {
  const MonthKey(this.year, this.month) : assert(month >= 1 && month <= 12, 'month must be 1..12');

  final int year;
  final int month;

  static final _re = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$');

  factory MonthKey.parse(String s) {
    final m = _re.firstMatch(s);
    if (m == null) throw FormatException('Not a YYYY-MM month: $s');
    return MonthKey(int.parse(m[1]!), int.parse(m[2]!));
  }

  static MonthKey? tryParse(String? s) {
    if (s == null) return null;
    try {
      return MonthKey.parse(s);
    } on FormatException {
      return null;
    }
  }

  factory MonthKey.fromDateTime(DateTime d) => MonthKey(d.year, d.month);

  int get _index => year * 12 + (month - 1);

  MonthKey add(int months) {
    final i = _index + months;
    return MonthKey(i ~/ 12, i % 12 + 1);
  }

  /// Number of months from [other] to this (this - other).
  int monthsSince(MonthKey other) => _index - other._index;

  /// Day 1..28 is always valid in every month.
  DateOnly dayOf(int day) => DateOnly(year, month, day);

  DateOnly get firstDay => DateOnly(year, month, 1);

  String toKey() => '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
  String toLongName() => '${_monthNames[month - 1]} $year';
  String toShortName() => '${_monthNames[month - 1].substring(0, 3)} $year';

  /// Every month from [from] to [toInclusive]; empty if from > to.
  static Iterable<MonthKey> range(MonthKey from, MonthKey toInclusive) sync* {
    for (var m = from; m <= toInclusive; m = m.add(1)) {
      yield m;
    }
  }

  static MonthKey min(MonthKey a, MonthKey b) => a <= b ? a : b;
  static MonthKey max(MonthKey a, MonthKey b) => a >= b ? a : b;

  @override
  int compareTo(MonthKey other) => _index.compareTo(other._index);
  bool operator <(MonthKey o) => _index < o._index;
  bool operator <=(MonthKey o) => _index <= o._index;
  bool operator >(MonthKey o) => _index > o._index;
  bool operator >=(MonthKey o) => _index >= o._index;

  @override
  bool operator ==(Object other) => other is MonthKey && other._index == _index;
  @override
  int get hashCode => _index.hashCode;
  @override
  String toString() => toKey();
}
