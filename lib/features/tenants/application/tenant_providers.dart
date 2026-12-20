import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/month_key.dart';
import '../../rent/application/rent_providers.dart';
import '../../rent/domain/payment.dart';
import '../../rent/domain/tenant_month_status.dart';
import '../../rooms/application/room_providers.dart';
import '../../rooms/domain/room.dart';
import '../domain/tenant.dart';

final tenantsProvider = StreamProvider<List<Tenant>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(tenantRepositoryProvider).watchAll(uid);
});

final activeTenantsProvider = Provider<List<Tenant>>(
    (ref) => (ref.watch(tenantsProvider).valueOrNull ?? const <Tenant>[]).where((t) => t.isActive).toList());

final pastTenantsProvider = Provider<List<Tenant>>((ref) {
  final list = (ref.watch(tenantsProvider).valueOrNull ?? const <Tenant>[]).where((t) => !t.isActive).toList()
    ..sort((a, b) => b.moveOutDate!.compareTo(a.moveOutDate!));
  return list;
});

final tenantByIdProvider = Provider.family<Tenant?, String>((ref, id) {
  for (final t in ref.watch(tenantsProvider).valueOrNull ?? const <Tenant>[]) {
    if (t.id == id) return t;
  }
  return null;
});

/// "101" for a tenant's current room, or the saved last room number.
String roomLabelFor(Tenant t, Map<String, Room> roomsById) {
  if (!t.isActive && t.lastRoomNumber != null) return t.lastRoomNumber!;
  return roomsById[t.roomId]?.roomNumber ?? t.lastRoomNumber ?? '–';
}

/// FR-TEN-10: active tenant (other than [excludeId]) that has [phone].
final duplicateActivePhoneProvider = Provider.family<Tenant?, ({String phone, String? excludeId})>((ref, q) {
  for (final t in ref.watch(activeTenantsProvider)) {
    if (t.phone == q.phone && t.id != q.excludeId) return t;
  }
  return null;
});

final tenantSearchProvider = StateProvider<String>((ref) => '');

class TenantListRow {
  const TenantListRow({required this.tenant, required this.roomLabel, required this.status});
  final Tenant tenant;
  final String roomLabel;
  final TenantMonthStatus? status; // current month
}

/// Tenants tab rows (FR-TEN-01, 02): active tenants, filtered by search, name asc.
final tenantListRowsProvider = Provider.autoDispose<List<TenantListRow>>((ref) {
  final q = ref.watch(tenantSearchProvider).trim().toLowerCase();
  final qd = q.replaceAll(RegExp(r'\D'), '');
  final month = ref.watch(currentMonthProvider);
  final statuses = {
    for (final s in ref.watch(monthStatusesProvider(month)).valueOrNull ?? const <TenantMonthStatus>[]) s.tenant.id: s
  };
  final rows = <TenantListRow>[];
  final rooms = ref.watch(roomsByIdProvider);
  for (final t in ref.watch(activeTenantsProvider)) {
    final label = roomLabelFor(t, rooms);
    final match = q.isEmpty ||
        t.name.toLowerCase().contains(q) ||
        (qd.isNotEmpty && t.phone.contains(qd)) ||
        label.toLowerCase().contains(q);
    if (match) rows.add(TenantListRow(tenant: t, roomLabel: label, status: statuses[t.id]));
  }
  rows.sort((a, b) => a.tenant.name.toLowerCase().compareTo(b.tenant.name.toLowerCase()));
  return rows;
});

final paymentsForTenantProvider = StreamProvider.autoDispose.family<List<Payment>, String>((ref, tenantId) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(paymentRepositoryProvider).watchTenant(uid, tenantId);
});

class TenantDetailVm {
  const TenantDetailVm({
    required this.tenant,
    required this.roomLabel,
    required this.current,
    required this.history,
    required this.oldDues,
  });
  final Tenant tenant;
  final String roomLabel;
  final TenantMonthStatus? current; // null for moved-out tenants
  final List<TenantMonthStatus> history; // month desc
  final int oldDues; // active: before current month; moved-out: total unpaid
}

final tenantDetailProvider = Provider.autoDispose.family<AsyncValue<TenantDetailVm?>, String>((ref, id) {
  final tenant = ref.watch(tenantByIdProvider(id));
  final owner = ref.watch(ownerValueProvider);
  final paymentsAsync = ref.watch(paymentsForTenantProvider(id));
  if (tenant == null) {
    return ref.watch(tenantsProvider).isLoading ? const AsyncValue.loading() : const AsyncValue.data(null);
  }
  if (owner == null) return const AsyncValue.loading();
  return paymentsAsync.whenData((payments) {
    final calc = ref.watch(rentCalculatorProvider);
    final today = ref.watch(todayProvider);
    final current = today.monthKey;
    final label = roomLabelFor(tenant, ref.watch(roomsByIdProvider));
    final last = tenant.moveOutDate == null ? current : MonthKey.min(tenant.moveOutDate!.monthKey, current);
    final byMonth = <MonthKey, List<Payment>>{};
    for (final p in payments) {
      (byMonth[p.month] ??= []).add(p);
    }
    for (final l in byMonth.values) {
      l.sort((a, b) => a.paidOn.compareTo(b.paidOn));
    }
    final months = MonthKey.range(tenant.billingFrom, last).toList().reversed;
    final history = [
      for (final m in months)
        calc.status(tenant, m, byMonth[m] ?? const [], dueDay: owner.rentDueDay, today: today, roomLabel: label),
    ];
    final cur =
        tenant.isActive && calc.isBilledIn(tenant, current) ? history.firstWhere((h) => h.month == current) : null;
    final dues =
        tenant.isActive ? calc.oldDues(tenant, payments, current) : calc.unpaidTotal(tenant, payments, current);
    return TenantDetailVm(tenant: tenant, roomLabel: label, current: cur, history: history, oldDues: dues);
  });
});
