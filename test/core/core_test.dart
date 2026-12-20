import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/core/clock.dart';
import 'package:pg_khata/core/date_only.dart';
import 'package:pg_khata/core/money.dart';
import 'package:pg_khata/core/month_key.dart';
import 'package:pg_khata/core/natural_sort.dart';
import 'package:pg_khata/core/phone.dart';
import 'package:pg_khata/core/validators.dart';

void main() {
  group('MonthKey', () {
    test('UT-MK-01 add wraps year', () {
      expect(MonthKey.parse('2026-12').add(1), const MonthKey(2027, 1));
      expect(const MonthKey(2027, 1).add(-1), const MonthKey(2026, 12));
      expect(const MonthKey(2026, 5).add(-17), const MonthKey(2024, 12));
    });
    test('UT-MK-02 parse rejects bad month', () {
      expect(() => MonthKey.parse('2026-13'), throwsFormatException);
      expect(() => MonthKey.parse('2026-1'), throwsFormatException);
    });
    test('formats and range', () {
      const m = MonthKey(2027, 1);
      expect(m.toKey(), '2027-01');
      expect(m.toLongName(), 'January 2027');
      expect(m.toShortName(), 'Jan 2027');
      expect(MonthKey.range(const MonthKey(2026, 11), const MonthKey(2027, 2)).map((e) => e.toKey()),
          ['2026-11', '2026-12', '2027-01', '2027-02']);
      expect(MonthKey.range(const MonthKey(2027, 2), const MonthKey(2027, 1)), isEmpty);
      expect(const MonthKey(2027, 3).monthsSince(const MonthKey(2026, 12)), 3);
    });
  });

  group('DateOnly', () {
    test('UT-DO-01 daysSince across year end and DST-like gaps', () {
      expect(const DateOnly(2027, 1, 2).daysSince(const DateOnly(2026, 12, 30)), 3);
      expect(const DateOnly(2026, 3, 30).daysSince(const DateOnly(2026, 3, 28)), 2);
      expect(const DateOnly(2024, 3, 1).daysSince(const DateOnly(2024, 2, 28)), 2); // leap year
    });
    test('parse validates real dates', () {
      expect(DateOnly.parse('2026-12-05'), const DateOnly(2026, 12, 5));
      expect(() => DateOnly.parse('2026-02-30'), throwsFormatException);
      expect(() => DateOnly.parse('2026-2-3'), throwsFormatException);
    });
    test('display and iso', () {
      expect(const DateOnly(2026, 12, 5).toDisplay(), '05 Dec 2026');
      expect(const DateOnly(2026, 12, 5).toIso(), '2026-12-05');
      expect(const DateOnly(2026, 12, 31).addDays(1), const DateOnly(2027, 1, 1));
    });
    test('clock helpers', () {
      final c = FixedClock(DateTime(2027, 1, 1, 0, 5));
      expect(c.today(), const DateOnly(2027, 1, 1));
      expect(c.currentMonth(), const MonthKey(2027, 1));
    });
  });

  group('Phone', () {
    test('UT-PH-01 normalises common formats', () {
      for (final s in ['+91 98450 12345', '098450 12345', '9845012345', '91-98450-12345']) {
        expect(normalizeIndianMobile(s), '9845012345', reason: s);
      }
    });
    test('UT-PH-02 rejects invalid', () {
      for (final s in ['5845012345', '98450', 'abc', '']) {
        expect(normalizeIndianMobile(s), isNull, reason: s);
      }
    });
    test('format', () => expect(formatIndianMobile('9845012345'), '+91 98450 12345'));
  });

  group('Money', () {
    test('UT-MY-01 Indian grouping', () {
      expect(formatRupees(125000), '₹1,25,000');
      expect(formatIndianNumber(125000), '1,25,000');
      expect(formatIndianNumber(6500), '6,500');
    });
    test('parseRupees', () {
      expect(parseRupees('₹ 7,500'), 7500);
      expect(parseRupees(''), isNull);
      expect(parseRupees('12.5'), isNull);
      expect(parseRupees('-5'), isNull);
    });
  });

  test('UT-NS-01 natural sort', () {
    final l = ['G-10', '101', 'G-2', '20']..sort(compareNatural);
    expect(l, ['20', '101', 'G-2', 'G-10']);
    final l2 = ['g-1', 'G-2', '201', '102', '101']..sort(compareNatural);
    expect(l2, ['101', '102', '201', 'g-1', 'G-2']);
  });

  group('UT-VA validators', () {
    const today = DateOnly(2026, 12, 20);
    test('login and otp', () {
      expect(Validators.loginMobile('98450 12345'), isNull);
      expect(Validators.loginMobile('12345'), isNotNull);
      expect(Validators.otp('123456'), isNull);
      expect(Validators.otp('12345'), 'Enter all 6 digits.');
    });
    test('pg name, template', () {
      expect(Validators.pgName('  '), 'Please enter your PG name.');
      expect(Validators.pgName('x' * 81), 'Keep it under 80 letters.');
      expect(Validators.pgName('Sri Sai PG'), isNull);
      expect(Validators.reminderTemplate(''), 'Message cannot be empty.');
      expect(Validators.reminderTemplate('x' * 1001), 'Keep it under 1000 letters.');
    });
    test('room', () {
      expect(Validators.roomNumber(''), 'Room number is required.');
      expect(Validators.roomNumber('G-2'), isNull);
      expect(Validators.roomNumber('A/1 b'), isNull);
      expect(Validators.roomNumber('10#'), 'Use letters, numbers, - or / only.');
      expect(Validators.totalBeds(0), isNotNull);
      expect(Validators.totalBeds(21), isNotNull);
      expect(Validators.totalBeds(3), isNull);
    });
    test('tenant', () {
      expect(Validators.tenantName('  '), 'Name is required.');
      expect(Validators.cleanName('  Ravi   Kumar '), 'Ravi Kumar');
      expect(Validators.tenantPhone('5845012345'), isNotNull);
      expect(Validators.rent('0'), 'Rent must be more than ₹0.');
      expect(Validators.rent('1000001'), 'Rent looks too high.');
      expect(Validators.rent('7,500'), isNull);
      expect(Validators.joiningDate(today.addDays(31), today), isNull);
      expect(Validators.joiningDate(today.addDays(32), today), isNotNull);
    });
    test('payment and move-out', () {
      expect(Validators.paymentAmount('0'), isNotNull);
      expect(Validators.paymentDate(today.addDays(1), today), isNotNull);
      expect(Validators.paymentDate(today, today), isNull);
      expect(Validators.note('x' * 201), isNotNull);
      const join = DateOnly(2026, 4, 3);
      expect(Validators.moveOutDate(const DateOnly(2026, 4, 2), join, today), isNotNull);
      expect(Validators.moveOutDate(today.addDays(1), join, today), isNotNull);
      expect(Validators.moveOutDate(today, join, today), isNull);
    });
  });
}
