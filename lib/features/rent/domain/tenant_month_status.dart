import 'package:meta/meta.dart';

import '../../../core/date_only.dart';
import '../../../core/month_key.dart';
import '../../tenants/domain/tenant.dart';
import 'payment.dart';

enum RentState { paid, partial, unpaid, notBilled }

/// Derived, never stored.
@immutable
class TenantMonthStatus {
  const TenantMonthStatus({
    required this.tenant,
    required this.month,
    required this.expected,
    required this.paid,
    required this.due,
    required this.state,
    required this.overdueDays,
    required this.roomLabel,
    required this.payments,
  });

  final Tenant tenant;
  final MonthKey month;
  final int expected;
  final int paid;
  final int due;
  final RentState state;
  final int overdueDays;
  final String roomLabel;
  final List<Payment> payments;

  bool get isUnpaid => state == RentState.unpaid || state == RentState.partial;
  int get extra => paid > expected ? paid - expected : 0;
}

@immutable
class RentSummary {
  const RentSummary({
    required this.expected,
    required this.collected,
    required this.pending,
    required this.paidCount,
    required this.unpaidCount,
    required this.billedCount,
    required this.dueDate,
  });

  final int expected;
  final int collected;
  final int pending;
  final int paidCount;
  final int unpaidCount;
  final int billedCount;
  final DateOnly dueDate;

  int get collectedPercent => expected == 0 ? 0 : (collected * 100 / expected).round();
}
