import 'date_only.dart';
import 'month_key.dart';

abstract class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();
  @override
  DateTime now() => DateTime.now();
}

class FixedClock implements Clock {
  FixedClock(this.value);
  DateTime value;
  @override
  DateTime now() => value;
}

extension ClockX on Clock {
  DateOnly today() => DateOnly.fromDateTime(now());
  MonthKey currentMonth() => today().monthKey;
}
