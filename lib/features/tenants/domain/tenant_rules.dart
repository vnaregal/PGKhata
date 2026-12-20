import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/month_key.dart';
import '../../../core/result.dart';
import '../../rent/domain/payment.dart';
import 'tenant.dart';

class TenantRules {
  const TenantRules();

  /// L-1: billing start for a NEW tenant.
  MonthKey initialBillingFrom(DateOnly joining, MonthKey current, {required bool earlierMonthsSettled}) {
    final jm = joining.monthKey;
    if (jm >= current) return jm;
    return earlierMonthsSettled ? current : jm;
  }

  /// FR-TEN-06: rent change applies from max(current, billingFrom) onward.
  /// Entries at or after that month are replaced; earlier months keep their amount.
  List<RentChange> applyRentChange(Tenant t, int newRent, MonthKey current) {
    final from = MonthKey.max(t.billingFrom, current);
    final kept = t.rentHistory.where((c) => c.effectiveFrom < from).toList();
    if (kept.isNotEmpty && kept.last.amount == newRent) return kept;
    return [...kept, RentChange(amount: newRent, effectiveFrom: from)];
  }

  /// L-13: new billingFrom after a joining-date edit, or a failure if payments would be hidden.
  /// Billing never extends backwards on edit.
  Result<MonthKey> billingFromAfterJoinEdit(Tenant t, DateOnly newJoin, List<Payment> tenantPayments) {
    final newBilling = MonthKey.max(newJoin.monthKey, t.billingFrom);
    final hidden = tenantPayments.any((p) => p.month < newBilling);
    return hidden ? const Result.fail(BusinessRuleFailure(BusinessRule.joinDateHidesPayments)) : Result.ok(newBilling);
  }

  /// When billingFrom moves forward, collapse entries before it into one entry
  /// starting at billingFrom with the amount that applied there.
  List<RentChange> shiftHistoryStart(List<RentChange> history, MonthKey billingFrom) {
    RentChange? atStart;
    final after = <RentChange>[];
    for (final c in history) {
      if (c.effectiveFrom <= billingFrom) {
        atStart = c;
      } else {
        after.add(c);
      }
    }
    final startAmount = (atStart ?? history.first).amount;
    return [RentChange(amount: startAmount, effectiveFrom: billingFrom), ...after];
  }

  /// Move-out with payments for months after the move-out month is blocked.
  bool hasPaymentsAfter(MonthKey moveOutMonth, List<Payment> tenantPayments) =>
      tenantPayments.any((p) => p.month > moveOutMonth);
}
