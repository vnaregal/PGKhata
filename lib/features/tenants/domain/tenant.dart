import 'package:meta/meta.dart';

import '../../../core/date_only.dart';
import '../../../core/month_key.dart';

enum TenantStatus {
  active('active'),
  movedOut('moved_out');

  const TenantStatus(this.firestoreValue);
  final String firestoreValue;

  static TenantStatus fromFirestore(String v) =>
      values.firstWhere((s) => s.firestoreValue == v, orElse: () => throw FormatException('status $v'));
}

@immutable
class RentChange {
  const RentChange({required this.amount, required this.effectiveFrom});
  final int amount;
  final MonthKey effectiveFrom;

  @override
  bool operator ==(Object other) =>
      other is RentChange && other.amount == amount && other.effectiveFrom == effectiveFrom;
  @override
  int get hashCode => Object.hash(amount, effectiveFrom);
  @override
  String toString() => 'RentChange($amount from $effectiveFrom)';
}

const _unset = Object();

@immutable
class Tenant {
  const Tenant({
    required this.id,
    required this.name,
    required this.phone,
    required this.roomId,
    required this.rentAmount,
    required this.rentHistory,
    required this.joiningDate,
    required this.billingFrom,
    required this.status,
    this.moveOutDate,
    this.lastRoomNumber,
    this.lastRemindedAt,
    this.hasPendingWrites = false,
  });

  final String id;
  final String name; // 1..80
  final String phone; // 10 digits
  final String roomId; // current room (or last room if moved out)
  final int rentAmount; // mirrors latest RentChange.amount
  final List<RentChange> rentHistory; // sorted by effectiveFrom asc, >= 1 entry
  final DateOnly joiningDate;
  final MonthKey billingFrom; // L-1
  final TenantStatus status;
  final DateOnly? moveOutDate; // set iff movedOut
  final String? lastRoomNumber; // L-5
  final DateTime? lastRemindedAt; // L-8
  final bool hasPendingWrites;

  bool get isActive => status == TenantStatus.active;

  Tenant copyWith({
    String? name,
    String? phone,
    String? roomId,
    int? rentAmount,
    List<RentChange>? rentHistory,
    DateOnly? joiningDate,
    MonthKey? billingFrom,
    TenantStatus? status,
    Object? moveOutDate = _unset,
    Object? lastRoomNumber = _unset,
    Object? lastRemindedAt = _unset,
  }) =>
      Tenant(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        roomId: roomId ?? this.roomId,
        rentAmount: rentAmount ?? this.rentAmount,
        rentHistory: rentHistory ?? this.rentHistory,
        joiningDate: joiningDate ?? this.joiningDate,
        billingFrom: billingFrom ?? this.billingFrom,
        status: status ?? this.status,
        moveOutDate: identical(moveOutDate, _unset) ? this.moveOutDate : moveOutDate as DateOnly?,
        lastRoomNumber: identical(lastRoomNumber, _unset) ? this.lastRoomNumber : lastRoomNumber as String?,
        lastRemindedAt: identical(lastRemindedAt, _unset) ? this.lastRemindedAt : lastRemindedAt as DateTime?,
      );
}

/// Data for creating a tenant (no id yet).
@immutable
class TenantDraft {
  const TenantDraft({
    required this.name,
    required this.phone,
    required this.roomId,
    required this.joiningDate,
    required this.billingFrom,
    required this.rentHistory,
  });
  final String name;
  final String phone;
  final String roomId;
  final DateOnly joiningDate;
  final MonthKey billingFrom;
  final List<RentChange> rentHistory;
}
