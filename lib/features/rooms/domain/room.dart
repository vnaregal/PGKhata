import 'package:meta/meta.dart';

import '../../tenants/domain/tenant.dart';

String roomKeyOf(String roomNumber) => roomNumber.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

@immutable
class Room {
  const Room({
    required this.id,
    required this.roomNumber,
    required this.roomKey,
    required this.totalBeds,
    this.hasPendingWrites = false,
  });

  final String id;
  final String roomNumber; // as typed, trimmed
  final String roomKey; // normalised for uniqueness
  final int totalBeds; // 1..20
  final bool hasPendingWrites;

  Room copyWith({String? roomNumber, int? totalBeds}) {
    final number = roomNumber ?? this.roomNumber;
    return Room(
      id: id,
      roomNumber: number,
      roomKey: roomKeyOf(number),
      totalBeds: totalBeds ?? this.totalBeds,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Room &&
      other.id == id &&
      other.roomNumber == roomNumber &&
      other.totalBeds == totalBeds &&
      other.hasPendingWrites == hasPendingWrites;

  @override
  int get hashCode => Object.hash(id, roomNumber, totalBeds, hasPendingWrites);
}

@immutable
class RoomOccupancy {
  const RoomOccupancy({required this.room, required this.occupied, required this.tenants});
  final Room room;
  final int occupied;
  final List<Tenant> tenants;
  int get vacant => room.totalBeds - occupied;
}

@immutable
class RoomsSummary {
  const RoomsSummary({required this.rooms, required this.beds, required this.vacant});
  final int rooms;
  final int beds;
  final int vacant;
}
