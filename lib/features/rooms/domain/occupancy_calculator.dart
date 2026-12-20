import 'dart:math';

import 'package:collection/collection.dart' show groupBy;

import '../../../core/natural_sort.dart';
import '../../tenants/domain/tenant.dart';
import 'room.dart';

class OccupancyCalculator {
  const OccupancyCalculator();

  List<RoomOccupancy> compute(List<Room> rooms, List<Tenant> tenants) {
    final byRoom = groupBy(tenants.where((t) => t.isActive), (Tenant t) => t.roomId);
    return rooms
        .map((r) => RoomOccupancy(
              room: r,
              occupied: byRoom[r.id]?.length ?? 0,
              tenants: byRoom[r.id] ?? const [],
            ))
        .toList()
      ..sort((a, b) => compareNatural(a.room.roomNumber, b.room.roomNumber));
  }

  RoomsSummary summarize(List<RoomOccupancy> list) => RoomsSummary(
        rooms: list.length,
        beds: list.fold(0, (s, o) => s + o.room.totalBeds),
        vacant: list.fold(0, (s, o) => s + max(o.room.totalBeds - o.occupied, 0)),
      );

  /// Active tenants pointing at a room that does not exist (a bug if it happens).
  List<Tenant> orphans(List<Room> rooms, List<Tenant> tenants) {
    final ids = rooms.map((r) => r.id).toSet();
    return tenants.where((t) => t.isActive && !ids.contains(t.roomId)).toList();
  }
}
