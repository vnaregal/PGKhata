import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/subscription_repository.dart';
import '../domain/subscription.dart';

final subscriptionRepositoryProvider =
    Provider((ref) => SubscriptionRepository(ref.watch(firestoreProvider), ref.watch(crashReporterProvider)));

final _configStreamProvider = StreamProvider<SubscriptionConfig>((ref) {
  if (ref.watch(uidProvider) == null) return const Stream.empty();
  return ref.watch(subscriptionRepositoryProvider).watchConfig();
});

/// Off while loading, when `config/app` is missing, or when it can't be read.
final subscriptionConfigProvider =
    Provider<SubscriptionConfig>((ref) => ref.watch(_configStreamProvider).valueOrNull ?? const SubscriptionConfig());

final _entitlementProvider = StreamProvider.family<Entitlement?, String>(
    (ref, uid) => ref.watch(subscriptionRepositoryProvider).watchEntitlement(uid));

/// The plan that applies right now. Rechecked daily, so an ended plan expires.
final planStatusProvider = Provider<PlanStatus>((ref) {
  final config = ref.watch(subscriptionConfigProvider);
  final uid = ref.watch(uidProvider);
  if (!config.enabled || uid == null) return const PlanStatus(enabled: false);
  final entitlement = ref.watch(_entitlementProvider(uid));
  ref.watch(todayProvider);
  return PlanStatus.resolve(
    config: config,
    entitlement: entitlement.valueOrNull,
    entitlementKnown: entitlement.hasValue && !entitlement.hasError,
    now: ref.watch(clockProvider).now(),
  );
});
