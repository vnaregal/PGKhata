import 'package:meta/meta.dart';

enum PlanId {
  free('free', 'free', 'Free'),
  pro('pro', 'pro', 'Pro'),
  proPlus('pro_plus', 'proPlus', 'Pro Plus');

  const PlanId(this.firestoreValue, this.configPrefix, this.label);
  final String firestoreValue;
  final String configPrefix; // field names in config/app, e.g. proPriceYearly
  final String label;

  /// Throws [FormatException] for an unknown value.
  static PlanId fromFirestore(String v) =>
      values.firstWhere((p) => p.firestoreValue == v, orElse: () => throw FormatException('Unknown plan: $v'));
}

@immutable
class Plan {
  const Plan({required this.id, required this.bedLimit, this.priceYearly = 0, this.priceMonthly = 0, this.offerYearly});

  final PlanId id;
  final int bedLimit;
  final int priceYearly; // whole rupees
  final int priceMonthly;
  final int? offerYearly; // first-year launch price, null = no offer
}

/// Used for every value that `config/app` does not set. Prices are proposals:
/// change them in Firebase, not here (LLD 21.2).
const kDefaultPlans = [
  Plan(id: PlanId.free, bedLimit: 10),
  Plan(id: PlanId.pro, bedLimit: 50, priceYearly: 1999, priceMonthly: 199, offerYearly: 999),
  Plan(id: PlanId.proPlus, bedLimit: 150, priceYearly: 3999, priceMonthly: 399),
];

/// The switch and plan values from `config/app`.
@immutable
class SubscriptionConfig {
  const SubscriptionConfig({this.enabled = false, this.plans = kDefaultPlans});

  final bool enabled;
  final List<Plan> plans;

  Plan plan(PlanId id) => plans.firstWhere((p) => p.id == id);
}

/// What the owner has paid for, from `entitlements/{uid}`. The app only reads it.
@immutable
class Entitlement {
  const Entitlement({required this.plan, this.validUntil});

  final PlanId plan;
  final DateTime? validUntil; // null = no end date

  bool isActive(DateTime now) => validUntil == null || now.isBefore(validUntil!);
}

/// The plan that applies to this owner right now.
@immutable
class PlanStatus {
  const PlanStatus({required this.enabled, this.plan});

  factory PlanStatus.resolve({
    required SubscriptionConfig config,
    required Entitlement? entitlement,
    required bool entitlementKnown,
    required DateTime now,
  }) {
    if (!config.enabled) return const PlanStatus(enabled: false);
    if (!entitlementKnown) return const PlanStatus(enabled: true);
    final active = entitlement != null && entitlement.isActive(now);
    return PlanStatus(enabled: true, plan: config.plan(active ? entitlement.plan : PlanId.free));
  }

  final bool enabled;

  /// Null while the switch is off, or until the owner's plan has loaded.
  final Plan? plan;

  /// Null = no limit.
  int? get bedLimit => plan?.bedLimit;

  /// Only growth is limited, so owners already above the limit keep their data
  /// and can still rename rooms or reduce beds.
  bool allowsBeds({required int current, required int next}) {
    final limit = bedLimit;
    return limit == null || next <= current || next <= limit;
  }
}
