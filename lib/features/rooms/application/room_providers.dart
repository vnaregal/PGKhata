import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../tenants/application/tenant_providers.dart';
import '../domain/room.dart';

final roomsProvider = StreamProvider<List<Room>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(roomRepositoryProvider).watchAll(uid);
});

final roomsByIdProvider = Provider<Map<String, Room>>(
    (ref) => {for (final r in ref.watch(roomsProvider).valueOrNull ?? const <Room>[]) r.id: r});

final roomOccupancyProvider = Provider<AsyncValue<List<RoomOccupancy>>>((ref) {
  final rooms = ref.watch(roomsProvider);
  final tenants = ref.watch(tenantsProvider);
  if (rooms.hasError) return AsyncValue.error(rooms.error!, rooms.stackTrace!);
  if (tenants.hasError) return AsyncValue.error(tenants.error!, tenants.stackTrace!);
  if (!rooms.hasValue || !tenants.hasValue) return const AsyncValue.loading();
  final calc = ref.watch(occupancyCalculatorProvider);
  final orphans = calc.orphans(rooms.value!, tenants.value!);
  if (orphans.isNotEmpty) {
    ref.read(crashReporterProvider).recordNonFatal(StateError('orphan tenants: ${orphans.length}'), StackTrace.current,
        reason: 'orphan_tenant_room');
  }
  return AsyncValue.data(calc.compute(rooms.value!, tenants.value!));
});

final roomsSummaryProvider = Provider<RoomsSummary?>((ref) {
  final occ = ref.watch(roomOccupancyProvider).valueOrNull;
  return occ == null ? null : ref.watch(occupancyCalculatorProvider).summarize(occ);
});

/// FR-ROOM-07 "Only with vacancy".
final vacancyFilterProvider = StateProvider<bool>((ref) => false);

final roomOccupancyByIdProvider = Provider.family<RoomOccupancy?, String>((ref, id) {
  final list = ref.watch(roomOccupancyProvider).valueOrNull;
  if (list == null) return null;
  for (final o in list) {
    if (o.room.id == id) return o;
  }
  return null;
});
