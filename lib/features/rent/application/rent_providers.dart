import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/month_key.dart';
import '../../rooms/application/room_providers.dart';
import '../../tenants/application/tenant_providers.dart';
import '../../tenants/domain/tenant.dart';
import '../domain/payment.dart';
import '../domain/rent_calculator.dart';
import '../domain/tenant_month_status.dart';

/// Payments of one month. The current month stays alive (it feeds three tabs);
/// other months are disposed shortly after the Rent tab moves away.
final paymentsForMonthProvider = StreamProvider.autoDispose.family<List<Payment>, MonthKey>((ref, m) {
  if (m == ref.watch(currentMonthProvider)) ref.keepAlive();
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(paymentRepositoryProvider).watchMonth(uid, m);
});

/// L-9: from the earliest billingFrom of any tenant up to the current month.
final rentMonthRangeProvider = Provider<(MonthKey, MonthKey)>((ref) {
  final current = ref.watch(currentMonthProvider);
  final tenants = ref.watch(tenantsProvider).valueOrNull ?? const <Tenant>[];
  var first = current;
  for (final t in tenants) {
    if (t.billingFrom < first) first = t.billingFrom;
  }
  return (first, current);
});

class SelectedRentMonth extends Notifier<MonthKey> {
  @override
  MonthKey build() => ref.watch(currentMonthProvider); // resets when the month rolls over

  void set(MonthKey m) {
    final (from, to) = ref.read(rentMonthRangeProvider);
    state = m < from ? from : (m > to ? to : m);
  }

  void step(int delta) => set(state.add(delta));
}

final selectedRentMonthProvider = NotifierProvider<SelectedRentMonth, MonthKey>(SelectedRentMonth.new);

/// One status per tenant billed in [m] (active, or moved out in/after m).
final monthStatusesProvider = Provider.autoDispose.family<AsyncValue<List<TenantMonthStatus>>, MonthKey>((ref, m) {
  final tenants = ref.watch(tenantsProvider);
  final payments = ref.watch(paymentsForMonthProvider(m));
  final owner = ref.watch(ownerValueProvider);
  if (tenants.hasError) return AsyncValue.error(tenants.error!, tenants.stackTrace!);
  if (payments.hasError) return AsyncValue.error(payments.error!, payments.stackTrace!);
  if (!tenants.hasValue || !payments.hasValue || owner == null) return const AsyncValue.loading();
  final calc = ref.watch(rentCalculatorProvider);
  final today = ref.watch(todayProvider);
  final rooms = ref.watch(roomsByIdProvider);
  final byTenant = groupBy(payments.value!, (Payment p) => p.tenantId);
  final out = <TenantMonthStatus>[];
  for (final t in tenants.value!) {
    if (!calc.isBilledIn(t, m)) continue;
    out.add(calc.status(t, m, byTenant[t.id] ?? const [],
        dueDay: owner.rentDueDay, today: today, roomLabel: roomLabelFor(t, rooms)));
  }
  return AsyncValue.data(out);
});

final rentSummaryProvider = Provider.autoDispose.family<RentSummary?, MonthKey>((ref, m) {
  final rows = ref.watch(monthStatusesProvider(m)).valueOrNull;
  final owner = ref.watch(ownerValueProvider);
  if (rows == null || owner == null) return null;
  return ref.watch(rentCalculatorProvider).summary(rows, m.dayOf(owner.rentDueDay));
});

enum RentFilter { all, unpaid, paid }

final rentFilterProvider = StateProvider<RentFilter>((ref) => RentFilter.all);

final rentRowsProvider = Provider.autoDispose.family<List<TenantMonthStatus>, MonthKey>((ref, m) {
  final rows = [...?ref.watch(monthStatusesProvider(m)).valueOrNull]..sort(compareRentRows);
  return switch (ref.watch(rentFilterProvider)) {
    RentFilter.all => rows,
    RentFilter.unpaid => rows.where((r) => r.due > 0).toList(),
    RentFilter.paid => rows.where((r) => r.due == 0).toList(),
  };
});

/// Reminders tab: active tenants, current month, due > 0.
final reminderRowsProvider = Provider.autoDispose<List<TenantMonthStatus>>((ref) {
  final m = ref.watch(currentMonthProvider);
  final rows = (ref.watch(monthStatusesProvider(m)).valueOrNull ?? const <TenantMonthStatus>[])
      .where((r) => r.tenant.isActive && r.due > 0)
      .toList()
    ..sort(compareReminderRows);
  return rows;
});

final unpaidBadgeCountProvider = Provider.autoDispose<int>((ref) => ref.watch(reminderRowsProvider).length);

/// Approximate number of documents with writes not yet on the server (LLD 13.11).
final pendingWritesProvider = Provider.autoDispose<int>((ref) {
  var n = 0;
  if (ref.watch(ownerProvider).valueOrNull?.hasPendingWrites ?? false) n++;
  n += (ref.watch(roomsProvider).valueOrNull ?? const []).where((r) => r.hasPendingWrites).length;
  n += (ref.watch(tenantsProvider).valueOrNull ?? const []).where((t) => t.hasPendingWrites).length;
  final m = ref.watch(selectedRentMonthProvider);
  n += (ref.watch(paymentsForMonthProvider(m)).valueOrNull ?? const []).where((p) => p.hasPendingWrites).length;
  return n;
});
