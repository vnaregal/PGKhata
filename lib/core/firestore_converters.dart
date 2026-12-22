import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/owner/domain/owner.dart';
import '../features/rent/domain/payment.dart';
import '../features/rooms/domain/room.dart';
import '../features/subscription/domain/subscription.dart';
import '../features/tenants/domain/tenant.dart';
import 'date_only.dart';
import 'month_key.dart';

/// Firestore <-> domain mapping. Lives outside domain/ so models stay Firebase-free.
class FsConvert {
  FsConvert._();

  static FieldValue get now => FieldValue.serverTimestamp();

  // ---------- owner ----------
  static Owner ownerFrom(String id, Map<String, dynamic> d) => Owner(
        id: id,
        phone: d['phone'] as String,
        pgName: d['pgName'] as String,
        rentDueDay: (d['rentDueDay'] as num).toInt(),
        reminderTemplate: d['reminderTemplate'] as String,
        schemaVersion: (d['schemaVersion'] as num?)?.toInt() ?? kSchemaVersion,
      );

  // ---------- subscription ----------

  /// Every field is optional: a missing or wrong value keeps the default, and
  /// anything but a real `true` leaves subscriptions off.
  static SubscriptionConfig subscriptionConfigFrom(Map<String, dynamic>? d) {
    int number(String key, int fallback) {
      final v = d?[key];
      return v is num && v > 0 ? v.toInt() : fallback;
    }

    return SubscriptionConfig(
      enabled: d?['subscriptionEnabled'] == true,
      plans: [
        for (final p in kDefaultPlans)
          Plan(
            id: p.id,
            bedLimit: number('${p.id.configPrefix}BedLimit', p.bedLimit),
            priceYearly: number('${p.id.configPrefix}PriceYearly', p.priceYearly),
            priceMonthly: number('${p.id.configPrefix}PriceMonthly', p.priceMonthly),
            offerYearly: d?['${p.id.configPrefix}OfferYearly'] == 0
                ? null
                : switch (number('${p.id.configPrefix}OfferYearly', p.offerYearly ?? 0)) { 0 => null, final v => v },
          ),
      ],
    );
  }

  static Entitlement entitlementFrom(Map<String, dynamic> d) => Entitlement(
        plan: PlanId.fromFirestore(d['plan'] as String),
        validUntil: (d['validUntil'] as Timestamp?)?.toDate(),
      );

  // ---------- room ----------
  static Room roomFrom(String id, Map<String, dynamic> d, {bool pending = false}) => Room(
        id: id,
        roomNumber: d['roomNumber'] as String,
        roomKey: d['roomKey'] as String,
        totalBeds: (d['totalBeds'] as num).toInt(),
        hasPendingWrites: pending,
      );

  static Map<String, Object?> roomFields(Room r) => {
        'roomNumber': r.roomNumber,
        'roomKey': r.roomKey,
        'totalBeds': r.totalBeds,
      };

  // ---------- tenant ----------
  static List<Map<String, Object>> rentHistoryTo(List<RentChange> h) => [
        for (final c in h) {'amount': c.amount, 'effectiveFrom': c.effectiveFrom.toKey()}
      ];

  static Tenant tenantFrom(String id, Map<String, dynamic> d, {bool pending = false}) {
    final history = (d['rentHistory'] as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .map((e) => RentChange(
              amount: (e['amount'] as num).toInt(),
              effectiveFrom: MonthKey.parse(e['effectiveFrom'] as String),
            ))
        .toList()
      ..sort((a, b) => a.effectiveFrom.compareTo(b.effectiveFrom));
    if (history.isEmpty) throw const FormatException('empty rentHistory');
    final joining = DateOnly.parse(d['joiningDate'] as String);
    final reminded = d['lastRemindedAt'];
    return Tenant(
      id: id,
      name: d['name'] as String,
      phone: d['phone'] as String,
      roomId: d['roomId'] as String,
      rentAmount: (d['rentAmount'] as num).toInt(),
      rentHistory: history,
      joiningDate: joining,
      billingFrom: MonthKey.tryParse(d['billingFrom'] as String?) ?? joining.monthKey,
      status: TenantStatus.fromFirestore(d['status'] as String),
      moveOutDate: DateOnly.tryParse(d['moveOutDate'] as String?),
      lastRoomNumber: d['lastRoomNumber'] as String?,
      lastRemindedAt: reminded is Timestamp ? reminded.toDate() : null,
      hasPendingWrites: pending,
    );
  }

  /// All tenant fields except createdAt/updatedAt.
  static Map<String, Object?> tenantFields(Tenant t) => {
        'name': t.name,
        'phone': t.phone,
        'roomId': t.roomId,
        'rentAmount': t.rentHistory.last.amount,
        'rentHistory': rentHistoryTo(t.rentHistory),
        'joiningDate': t.joiningDate.toIso(),
        'billingFrom': t.billingFrom.toKey(),
        'status': t.status.firestoreValue,
        'moveOutDate': t.moveOutDate?.toIso(),
        'lastRoomNumber': t.lastRoomNumber,
        'lastRemindedAt': t.lastRemindedAt == null ? null : Timestamp.fromDate(t.lastRemindedAt!),
      };

  // ---------- payment ----------
  static Payment paymentFrom(String id, Map<String, dynamic> d, {bool pending = false}) => Payment(
        id: id,
        tenantId: d['tenantId'] as String,
        month: MonthKey.parse(d['month'] as String),
        amount: (d['amount'] as num).toInt(),
        paidOn: DateOnly.parse(d['paidOn'] as String),
        mode: PaymentMode.fromFirestore(d['mode'] as String),
        note: (d['note'] as String?) ?? '',
        hasPendingWrites: pending,
      );
}
