import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/core/clock.dart';
import 'package:pg_khata/core/date_only.dart';
import 'package:pg_khata/core/failures.dart';
import 'package:pg_khata/core/month_key.dart';
import 'package:pg_khata/features/owner/domain/owner.dart';
import 'package:pg_khata/features/reminders/domain/reminder_builder.dart';
import 'package:pg_khata/features/rent/domain/payment.dart';
import 'package:pg_khata/features/rent/domain/rent_calculator.dart';
import 'package:pg_khata/features/rent/domain/tenant_month_status.dart';
import 'package:pg_khata/features/rooms/domain/occupancy_calculator.dart';
import 'package:pg_khata/features/rooms/domain/room.dart';
import 'package:pg_khata/features/tenants/domain/tenant.dart';
import 'package:pg_khata/features/tenants/domain/tenant_rules.dart';

const dec = MonthKey(2026, 12);
const nov = MonthKey(2026, 11);
const jan = MonthKey(2027, 1);

Tenant tenant({
  String id = 't1',
  String name = 'Ravi Kumar',
  String roomId = 'r1',
  int rent = 6000,
  List<RentChange>? history,
  MonthKey billingFrom = const MonthKey(2026, 4),
  DateOnly joining = const DateOnly(2026, 4, 3),
  DateOnly? moveOut,
}) {
  final h = history ?? [RentChange(amount: rent, effectiveFrom: billingFrom)];
  return Tenant(
    id: id,
    name: name,
    phone: '9845012345',
    roomId: roomId,
    rentAmount: h.last.amount,
    rentHistory: h,
    joiningDate: joining,
    billingFrom: billingFrom,
    status: moveOut == null ? TenantStatus.active : TenantStatus.movedOut,
    moveOutDate: moveOut,
  );
}

int _pid = 0;
Payment pay(int amount, {MonthKey month = dec, String tenantId = 't1'}) => Payment(
      id: 'p${_pid++}',
      tenantId: tenantId,
      month: month,
      amount: amount,
      paidOn: month.dayOf(3),
      mode: PaymentMode.cash,
    );

void main() {
  const calc = RentCalculator();
  const rules = TenantRules();

  TenantMonthStatus st(Tenant t, List<Payment> ps,
          {MonthKey m = dec, DateOnly today = const DateOnly(2026, 12, 20), int dueDay = 5}) =>
      calc.status(t, m, ps, dueDay: dueDay, today: today, roomLabel: '101');

  group('RentCalculator', () {
    test('UT-RC-01 not billed before billingFrom', () {
      expect(calc.isBilledIn(tenant(billingFrom: dec), nov), isFalse);
      expect(st(tenant(billingFrom: dec), [], m: nov).state, RentState.notBilled);
      expect(calc.expected(tenant(billingFrom: dec), nov), 0);
    });
    test('UT-RC-02 move-out month billed in full', () {
      final t = tenant(moveOut: const DateOnly(2026, 12, 15));
      expect(calc.isBilledIn(t, dec), isTrue);
      expect(calc.expected(t, dec), 6000);
    });
    test('UT-RC-03 not billed after move-out month', () {
      expect(calc.isBilledIn(tenant(moveOut: const DateOnly(2026, 12, 15)), jan), isFalse);
    });
    test('UT-RC-04 rent for month uses history', () {
      final t = tenant(history: const [
        RentChange(amount: 7500, effectiveFrom: MonthKey(2026, 4)),
        RentChange(amount: 8000, effectiveFrom: MonthKey(2026, 12)),
      ]);
      expect(calc.rentFor(t, nov), 7500);
      expect(calc.rentFor(t, dec), 8000);
      expect(calc.rentFor(t, jan), 8000);
      expect(calc.rentFor(t, const MonthKey(2026, 3)), 7500);
    });
    test('UT-RC-05 no payments → unpaid', () {
      final s = st(tenant(), []);
      expect(s.state, RentState.unpaid);
      expect(s.due, 6000);
    });
    test('UT-RC-06 partial', () {
      final s = st(tenant(), [pay(4000)]);
      expect(s.state, RentState.partial);
      expect(s.due, 2000);
    });
    test('UT-RC-07 two payments sum to paid', () {
      expect(st(tenant(), [pay(4000), pay(2000)]).state, RentState.paid);
    });
    test('UT-RC-08 overpayment is paid, extra noted', () {
      final s = st(tenant(), [pay(6500)]);
      expect(s.state, RentState.paid);
      expect(s.due, 0);
      expect(s.extra, 500);
    });
    test('UT-RC-09 summary excludes extra from collected', () {
      final rows = [
        st(tenant(id: 'a'), [pay(6500, tenantId: 'a')]),
        st(tenant(id: 'b'), [pay(4000, tenantId: 'b')]),
        st(tenant(id: 'c'), []),
      ];
      final s = calc.summary(rows, dec.dayOf(5));
      expect(s.expected, 18000);
      expect(s.collected, 10000);
      expect(s.pending, 8000);
      expect(s.paidCount, 1);
      expect(s.unpaidCount, 2);
      expect(s.collectedPercent, 56);
    });
    test('UT-RC-10 overdue 3 days', () {
      expect(st(tenant(), [], today: const DateOnly(2026, 12, 8)).overdueDays, 3);
    });
    test('UT-RC-11 not overdue on due day', () {
      expect(st(tenant(), [], today: const DateOnly(2026, 12, 5)).overdueDays, 0);
    });
    test('UT-RC-12 paid is never overdue', () {
      expect(st(tenant(), [pay(6000)], today: const DateOnly(2026, 12, 20)).overdueDays, 0);
    });
    test('UT-RC-13 rollover: new month, all billed tenants unpaid', () {
      final clock = FixedClock(DateTime(2026, 12, 31, 23, 59));
      expect(clock.currentMonth(), dec);
      clock.value = DateTime(2027, 1, 1, 0, 1);
      final m = clock.currentMonth();
      expect(m, jan);
      final rows = [tenant(id: 'a'), tenant(id: 'b')].map((t) => st(t, [], m: m, today: clock.today()));
      expect(rows.every((r) => r.state == RentState.unpaid), isTrue);
    });
    test('UT-RC-14 old dues: sum of gaps only', () {
      final t = tenant(billingFrom: const MonthKey(2026, 9), joining: const DateOnly(2026, 9, 1));
      final ps = [
        pay(6000, month: const MonthKey(2026, 9)),
        pay(4000, month: const MonthKey(2026, 10)),
        pay(6000, month: nov),
        // December (current) not counted.
      ];
      expect(calc.oldDues(t, ps, dec), 2000);
    });
    test('UT-RC-15 old dues for moved-out tenant include move-out month only', () {
      final t = tenant(
          billingFrom: const MonthKey(2026, 9),
          joining: const DateOnly(2026, 9, 1),
          moveOut: const DateOnly(2026, 10, 20));
      expect(calc.oldDues(t, [pay(6000, month: const MonthKey(2026, 9))], jan), 6000);
      expect(calc.unpaidTotal(t, [pay(6000, month: const MonthKey(2026, 9))], jan), 6000);
    });
    test('sort orders', () {
      final a = st(tenant(id: 'a', name: 'Anil'), [pay(6000, tenantId: 'a')]);
      final b = st(tenant(id: 'b', name: 'Bala'), []);
      final c = st(tenant(id: 'c', name: 'Chandra'), [pay(1000, tenantId: 'c')]);
      final rows = [a, b, c]..sort(compareRentRows);
      expect(rows.map((r) => r.tenant.name), ['Bala', 'Chandra', 'Anil']);
      final rem = [c, b]..sort(compareReminderRows);
      expect(rem.map((r) => r.tenant.name), ['Bala', 'Chandra']); // same overdue, higher due first
    });
  });

  group('TenantRules', () {
    test('UT-TR-01 earlier months settled → current month', () {
      expect(rules.initialBillingFrom(const DateOnly(2026, 9, 10), dec, earlierMonthsSettled: true), dec);
    });
    test('UT-TR-02 not settled → joining month', () {
      expect(rules.initialBillingFrom(const DateOnly(2026, 9, 10), dec, earlierMonthsSettled: false),
          const MonthKey(2026, 9));
    });
    test('UT-TR-03 future joiner → joining month', () {
      expect(rules.initialBillingFrom(const DateOnly(2027, 1, 2), dec, earlierMonthsSettled: true), jan);
    });
    test('UT-TR-04 changing rent twice in current month keeps one entry', () {
      var t = tenant(rent: 7500);
      t = t.copyWith(rentHistory: rules.applyRentChange(t, 8000, dec));
      t = t.copyWith(rentHistory: rules.applyRentChange(t, 8500, dec));
      expect(t.rentHistory, const [
        RentChange(amount: 7500, effectiveFrom: MonthKey(2026, 4)),
        RentChange(amount: 8500, effectiveFrom: dec),
      ]);
    });
    test('UT-TR-05 future joiner rent change replaces entry at billingFrom', () {
      final t = tenant(billingFrom: jan, joining: const DateOnly(2027, 1, 2), rent: 6000);
      expect(rules.applyRentChange(t, 6500, dec), const [RentChange(amount: 6500, effectiveFrom: jan)]);
    });
    test('UT-TR-06 join edit hiding payments fails', () {
      final t = tenant(billingFrom: nov, joining: const DateOnly(2026, 11, 1));
      final r = rules.billingFromAfterJoinEdit(t, const DateOnly(2026, 12, 1), [pay(6000, month: nov)]);
      expect((r.failureOrNull as BusinessRuleFailure).rule, BusinessRule.joinDateHidesPayments);
      final ok = rules.billingFromAfterJoinEdit(t, const DateOnly(2026, 12, 1), [pay(6000)]);
      expect(ok.valueOrNull, dec);
      final back = rules.billingFromAfterJoinEdit(t, const DateOnly(2026, 6, 1), []);
      expect(back.valueOrNull, nov, reason: 'billing never extends backwards');
    });
    test('shiftHistoryStart collapses earlier entries', () {
      final h = rules.shiftHistoryStart(const [
        RentChange(amount: 7000, effectiveFrom: MonthKey(2026, 4)),
        RentChange(amount: 7500, effectiveFrom: MonthKey(2026, 8)),
        RentChange(amount: 8000, effectiveFrom: dec),
      ], const MonthKey(2026, 10));
      expect(h, const [
        RentChange(amount: 7500, effectiveFrom: MonthKey(2026, 10)),
        RentChange(amount: 8000, effectiveFrom: dec),
      ]);
    });
    test('payments after move-out', () {
      expect(rules.hasPaymentsAfter(nov, [pay(1, month: dec)]), isTrue);
      expect(rules.hasPaymentsAfter(dec, [pay(1, month: dec)]), isFalse);
    });
  });

  group('OccupancyCalculator', () {
    const occ = OccupancyCalculator();
    const r1 = Room(id: 'r1', roomNumber: 'G-10', roomKey: 'g-10', totalBeds: 3);
    const r2 = Room(id: 'r2', roomNumber: '101', roomKey: '101', totalBeds: 2);
    test('UT-OC-01 moved-out tenants free beds', () {
      final list = occ.compute([
        r1
      ], [
        tenant(id: 'a', roomId: 'r1'),
        tenant(id: 'b', roomId: 'r1'),
        tenant(id: 'c', roomId: 'r1', moveOut: const DateOnly(2026, 11, 1)),
      ]);
      expect(list.single.occupied, 2);
      expect(list.single.vacant, 1);
    });
    test('UT-OC-02 summary and natural order', () {
      final list = occ.compute([r1, r2], [tenant(id: 'a', roomId: 'r2'), tenant(id: 'b', roomId: 'r2')]);
      expect(list.map((o) => o.room.roomNumber), ['101', 'G-10']);
      final s = occ.summarize(list);
      expect((s.rooms, s.beds, s.vacant), (2, 5, 3));
    });
    test('orphans', () {
      expect(occ.orphans([r1], [tenant(roomId: 'zz')]).length, 1);
    });
    test('roomKey normalises', () => expect(roomKeyOf(' G-2  '), 'g-2'));
  });

  group('ReminderBuilder', () {
    const b = ReminderBuilder();
    const owner = Owner(
        id: 'u',
        phone: '+919845012345',
        pgName: 'Sri Sai PG',
        rentDueDay: 5,
        reminderTemplate: kDefaultReminderTemplate);
    final s = const RentCalculator()
        .status(tenant(rent: 6500), dec, const [], dueDay: 5, today: const DateOnly(2026, 12, 20), roomLabel: '101');

    test('UT-RB-01 default template, no double ₹', () {
      final text = b.build(template: kDefaultReminderTemplate, owner: owner, s: s);
      expect(
          text,
          'Hi Ravi Kumar, this is a reminder from Sri Sai PG. Your rent of ₹6,500 for December 2026 '
          'is due on 05 Dec 2026. Please pay at the earliest. Thank you.');
      expect(text.contains('₹₹'), isFalse);
    });
    test('UT-RB-02 unknown placeholder kept', () {
      expect(b.build(template: 'Hi {name} {foo} room {room} rent {rent}', owner: owner, s: s),
          'Hi Ravi Kumar {foo} room 101 rent 6,500');
    });
    test('UT-RB-03 Kannada template', () {
      expect(b.build(template: 'ನಮಸ್ಕಾರ {name}, ಬಾಡಿಗೆ ₹{due_amount}', owner: owner, s: s),
          'ನಮಸ್ಕಾರ Ravi Kumar, ಬಾಡಿಗೆ ₹6,500');
    });
    test('UT-RB-04 wa.me URI encoding', () {
      final uri = b.whatsAppUri('9845012345', 'Hi Ravi\n₹6,500');
      expect(uri.toString(), 'https://wa.me/919845012345?text=Hi%20Ravi%0A%E2%82%B96%2C500');
      expect(b.smsUri('9845012345', 'a b').toString(), 'sms:+919845012345?body=a%20b');
    });
  });
}
