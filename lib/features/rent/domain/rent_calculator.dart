import 'dart:math';

import 'package:collection/collection.dart';

import '../../../core/date_only.dart';
import '../../../core/month_key.dart';
import '../../tenants/domain/tenant.dart';
import 'payment.dart';
import 'tenant_month_status.dart';

class RentCalculator {
  const RentCalculator();

  /// FR-RENT-10 / D-2: billed from billingFrom up to and including the move-out month.
  bool isBilledIn(Tenant t, MonthKey m) =>
      t.billingFrom <= m && (t.moveOutDate == null || t.moveOutDate!.monthKey >= m);

  /// Latest rent entry with effectiveFrom <= m; if m is before every entry, the first.
  int rentFor(Tenant t, MonthKey m) {
    RentChange? hit;
    for (final c in t.rentHistory) {
      if (c.effectiveFrom <= m) hit = c;
    }
    return (hit ?? t.rentHistory.first).amount;
  }

  int expected(Tenant t, MonthKey m) => isBilledIn(t, m) ? rentFor(t, m) : 0;

  TenantMonthStatus status(
    Tenant t,
    MonthKey m,
    List<Payment> paymentsForTenantMonth, {
    required int dueDay,
    required DateOnly today,
    required String roomLabel,
  }) {
    final billed = isBilledIn(t, m);
    final exp = billed ? rentFor(t, m) : 0;
    final paid = paymentsForTenantMonth.fold(0, (s, p) => s + p.amount);
    final due = max(exp - paid, 0);
    final state = !billed
        ? RentState.notBilled
        : due == 0
            ? RentState.paid
            : paid > 0
                ? RentState.partial
                : RentState.unpaid;
    final dueDate = m.dayOf(dueDay);
    final od = (due > 0 && today > dueDate) ? today.daysSince(dueDate) : 0;
    return TenantMonthStatus(
      tenant: t,
      month: m,
      expected: exp,
      paid: paid,
      due: due,
      state: state,
      overdueDays: od,
      roomLabel: roomLabel,
      payments: paymentsForTenantMonth,
    );
  }

  RentSummary summary(List<TenantMonthStatus> billed, DateOnly dueDate) {
    final exp = billed.fold(0, (s, r) => s + r.expected);
    // Extra paid does not inflate "collected" (D-3).
    final col = billed.fold(0, (s, r) => s + min(r.paid, r.expected));
    final paidN = billed.where((r) => r.due == 0).length;
    return RentSummary(
      expected: exp,
      collected: col,
      pending: exp - col,
      paidCount: paidN,
      unpaidCount: billed.length - paidN,
      billedCount: billed.length,
      dueDate: dueDate,
    );
  }

  /// FR-RENT-12: sum of dues from billingFrom to the month before [current]
  /// (or to the move-out month for past tenants).
  int oldDues(Tenant t, List<Payment> allTenantPayments, MonthKey current) {
    final byMonth = groupBy(allTenantPayments, (Payment p) => p.month);
    final last = t.moveOutDate == null ? current.add(-1) : MonthKey.min(t.moveOutDate!.monthKey, current.add(-1));
    var sum = 0;
    for (final m in MonthKey.range(t.billingFrom, last)) {
      final paid = (byMonth[m] ?? const <Payment>[]).fold(0, (s, p) => s + p.amount);
      sum += max(expected(t, m) - paid, 0);
    }
    return sum;
  }

  /// Unpaid for a past tenant: includes the move-out month.
  int unpaidTotal(Tenant t, List<Payment> allTenantPayments, MonthKey current) {
    final byMonth = groupBy(allTenantPayments, (Payment p) => p.month);
    final last = t.moveOutDate == null ? current : MonthKey.min(t.moveOutDate!.monthKey, current);
    var sum = 0;
    for (final m in MonthKey.range(t.billingFrom, last)) {
      final paid = (byMonth[m] ?? const <Payment>[]).fold(0, (s, p) => s + p.amount);
      sum += max(expected(t, m) - paid, 0);
    }
    return sum;
  }
}

/// Sort orders from LLD 7.2.
int compareRentRows(TenantMonthStatus a, TenantMonthStatus b) {
  final ua = a.due > 0 ? 0 : 1, ub = b.due > 0 ? 0 : 1;
  if (ua != ub) return ua.compareTo(ub);
  final od = b.overdueDays.compareTo(a.overdueDays);
  if (od != 0) return od;
  return a.tenant.name.toLowerCase().compareTo(b.tenant.name.toLowerCase());
}

int compareReminderRows(TenantMonthStatus a, TenantMonthStatus b) {
  final od = b.overdueDays.compareTo(a.overdueDays);
  if (od != 0) return od;
  final d = b.due.compareTo(a.due);
  if (d != 0) return d;
  return a.tenant.name.toLowerCase().compareTo(b.tenant.name.toLowerCase());
}
