import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/money.dart';
import '../../../core/month_key.dart';
import '../../../core/result.dart';
import '../../../core/validators.dart';
import '../../tenants/application/tenant_providers.dart';
import '../domain/payment.dart';

final paymentControllerProvider = Provider((ref) => PaymentController(ref));

class PaymentController {
  PaymentController(this._ref);
  final Ref _ref;

  String? get _uid => _ref.read(uidProvider);

  Map<String, String> _validate(String amount, DateOnly? paidOn, String note) {
    final today = _ref.read(todayProvider);
    final e = <String, String>{};
    final a = Validators.paymentAmount(amount);
    if (a != null) e['amount'] = a;
    final d = Validators.paymentDate(paidOn, today);
    if (d != null) e['paidOn'] = d;
    final n = Validators.note(note);
    if (n != null) e['note'] = n;
    return e;
  }

  /// [alreadyPaid] = sum of the tenant's other payments for [month]; used for
  /// the analytics type and the success message.
  Result<String> addPayment({
    required String tenantId,
    required MonthKey month,
    required String amount,
    required DateOnly? paidOn,
    required PaymentMode mode,
    String note = '',
  }) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final t = _ref.read(tenantByIdProvider(tenantId));
    if (t == null) return const Result.fail(BusinessRuleFailure(BusinessRule.tenantNotFound));
    final calc = _ref.read(rentCalculatorProvider);
    if (!calc.isBilledIn(t, month)) {
      return const Result.fail(BusinessRuleFailure(BusinessRule.notBilledInMonth));
    }
    final errors = _validate(amount, paidOn, note);
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));
    final value = parseRupees(amount)!;
    _ref.read(paymentRepositoryProvider).add(uid,
        PaymentDraft(tenantId: tenantId, month: month, amount: value, paidOn: paidOn!, mode: mode, note: note.trim()));
    return Result.ok(t.name);
  }

  Result<void> updatePayment(Payment p,
      {required String amount, required DateOnly? paidOn, required PaymentMode mode, String note = ''}) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final errors = _validate(amount, paidOn, note);
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));
    final value = parseRupees(amount)!;
    _ref
        .read(paymentRepositoryProvider)
        .update(uid, p.copyWith(amount: value, paidOn: paidOn, mode: mode, note: note.trim()));
    _ref.read(analyticsProvider).log('payment_edited', {'amount_changed': value != p.amount});
    return const Result.ok(null);
  }

  Result<void> deletePayment(String paymentId) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    _ref.read(paymentRepositoryProvider).delete(uid, paymentId);
    _ref.read(analyticsProvider).log('payment_deleted');
    return const Result.ok(null);
  }

  void logMarked({required String type, required PaymentMode mode, required bool current}) => _ref
      .read(analyticsProvider)
      .log('payment_marked', {'type': type, 'mode': mode.firestoreValue, 'month_rel': current ? 'current' : 'past'});
}
