import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/date_only.dart';
import '../../../core/failure_mapper.dart';
import '../../../core/failures.dart';
import '../../../core/money.dart';
import '../../../core/phone.dart';
import '../../../core/result.dart';
import '../../../core/validators.dart';
import '../../rooms/application/room_providers.dart';
import '../../rooms/domain/room.dart';
import '../domain/tenant.dart';
import 'tenant_providers.dart';

final tenantControllerProvider = Provider((ref) => TenantController(ref));

/// Raw form input from the tenant sheet.
class TenantForm {
  const TenantForm({
    required this.name,
    required this.phone,
    required this.rent,
    required this.joiningDate,
    required this.roomId,
    this.earlierMonthsSettled = true,
    this.fromContacts = false,
  });
  final String name;
  final String phone;
  final String rent;
  final DateOnly? joiningDate;
  final String? roomId;
  final bool earlierMonthsSettled;
  final bool fromContacts;
}

class TenantController {
  TenantController(this._ref);
  final Ref _ref;

  String? get _uid => _ref.read(uidProvider);
  DateOnly get _today => _ref.read(todayProvider);

  RoomOccupancy? _occ(String roomId) => (_ref.read(roomOccupancyProvider).valueOrNull ?? const <RoomOccupancy>[])
      .where((o) => o.room.id == roomId)
      .firstOrNull;

  Map<String, String> validate(TenantForm f, {String? currentRoomId}) {
    final e = <String, String>{};
    void put(String k, String? v) {
      if (v != null) e[k] = v;
    }

    put('name', Validators.tenantName(f.name));
    put('phone', Validators.tenantPhone(f.phone));
    put('rent', Validators.rent(f.rent));
    put('joiningDate', Validators.joiningDate(f.joiningDate, _today));
    if (f.roomId == null) {
      e['roomId'] = 'Choose a room.';
    } else if (f.roomId != currentRoomId) {
      final occ = _occ(f.roomId!);
      if (occ == null) {
        e['roomId'] = 'Choose a room.';
      } else if (occ.vacant <= 0) {
        e['roomId'] = 'Room ${occ.room.roomNumber} is full. Choose another room.';
      }
    }
    return e;
  }

  Result<String> addTenant(TenantForm f) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final errors = validate(f);
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));
    final rules = _ref.read(tenantRulesProvider);
    final current = _ref.read(currentMonthProvider);
    final billing = rules.initialBillingFrom(f.joiningDate!, current, earlierMonthsSettled: f.earlierMonthsSettled);
    final rent = parseRupees(f.rent)!;
    final id = _ref.read(tenantRepositoryProvider).add(
        uid,
        TenantDraft(
          name: Validators.cleanName(f.name),
          phone: normalizeIndianMobile(f.phone)!,
          roomId: f.roomId!,
          joiningDate: f.joiningDate!,
          billingFrom: billing,
          rentHistory: [RentChange(amount: rent, effectiveFrom: billing)],
        ));
    _ref.read(analyticsProvider).log('tenant_added', {
      'from_contacts': f.fromContacts,
      'back_dues': f.joiningDate!.monthKey < current && !f.earlierMonthsSettled,
      'future_join': f.joiningDate!.monthKey > current,
    });
    return Result.ok(id);
  }

  /// Returns a short success message, e.g. "Saved. Moved to room 203".
  Future<Result<String>> updateTenant(String id, TenantForm f) async {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final t = _ref.read(tenantByIdProvider(id));
    if (t == null) return const Result.fail(BusinessRuleFailure(BusinessRule.tenantNotFound));
    final errors = validate(f, currentRoomId: t.roomId);
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));

    final rules = _ref.read(tenantRulesProvider);
    final calc = _ref.read(rentCalculatorProvider);
    final current = _ref.read(currentMonthProvider);
    final newRent = parseRupees(f.rent)!;
    var updated = t.copyWith(
      name: Validators.cleanName(f.name),
      phone: normalizeIndianMobile(f.phone)!,
      roomId: f.roomId,
    );

    final joinChanged = f.joiningDate! != t.joiningDate;
    if (joinChanged) {
      final payments = await _ref.read(paymentRepositoryProvider).tenantPaymentsFromCache(uid, id);
      final r = rules.billingFromAfterJoinEdit(t, f.joiningDate!, payments);
      if (r case Fail(:final failure)) return Result.fail(failure);
      final billing = r.valueOrNull!;
      updated = updated.copyWith(
        joiningDate: f.joiningDate,
        billingFrom: billing,
        rentHistory: billing != t.billingFrom ? rules.shiftHistoryStart(t.rentHistory, billing) : null,
      );
    }

    final rentChanged = newRent != calc.rentFor(updated, current);
    if (rentChanged) {
      final h = rules.applyRentChange(updated, newRent, current);
      updated = updated.copyWith(rentHistory: h, rentAmount: h.last.amount);
    } else {
      updated = updated.copyWith(rentAmount: updated.rentHistory.last.amount);
    }

    _ref.read(tenantRepositoryProvider).update(uid, updated);
    final roomChanged = f.roomId != t.roomId;
    _ref
        .read(analyticsProvider)
        .log('tenant_updated', {'room_changed': roomChanged, 'rent_changed': rentChanged, 'join_changed': joinChanged});
    if (roomChanged) {
      final room = _ref.read(roomsByIdProvider)[f.roomId];
      return Result.ok('Saved. Moved to room ${room?.roomNumber ?? ''}');
    }
    return const Result.ok('Tenant updated');
  }

  Future<Result<void>> moveOut(String id, DateOnly? date) async {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final t = _ref.read(tenantByIdProvider(id));
    if (t == null) return const Result.fail(BusinessRuleFailure(BusinessRule.tenantNotFound));
    final err = Validators.moveOutDate(date, t.joiningDate, _today);
    if (err != null) return Result.fail(ValidationFailure({'moveOutDate': err}));
    final payments = await _ref.read(paymentRepositoryProvider).tenantPaymentsFromCache(uid, id);
    if (_ref.read(tenantRulesProvider).hasPaymentsAfter(date!.monthKey, payments)) {
      return const Result.fail(BusinessRuleFailure(BusinessRule.paymentsAfterMoveOut));
    }
    final roomNo = _ref.read(roomsByIdProvider)[t.roomId]?.roomNumber ?? t.lastRoomNumber ?? '-';
    _ref.read(tenantRepositoryProvider).moveOut(uid, id, date, roomNo);
    _ref.read(analyticsProvider).log('tenant_moved_out');
    return const Result.ok(null);
  }

  Result<void> undoMoveOut(String id, String roomId) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final occ = _occ(roomId);
    if (occ == null) return const Result.fail(BusinessRuleFailure(BusinessRule.roomNotFound));
    if (occ.vacant <= 0) return const Result.fail(BusinessRuleFailure(BusinessRule.roomFull));
    _ref.read(tenantRepositoryProvider).undoMoveOut(uid, id, roomId);
    _ref.read(analyticsProvider).log('tenant_move_out_undone');
    return const Result.ok(null);
  }

  /// DPDP delete. Needs internet (L-10).
  Future<Result<int>> deletePermanently(String id) async {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    try {
      final n = await _ref.read(tenantRepositoryProvider).deletePermanently(uid, id);
      _ref.read(analyticsProvider).log('tenant_deleted', {'payment_count_bucket': _bucket(n)});
      return Result.ok(n);
    } catch (e, s) {
      final f = mapFailure(e);
      if (f is UnknownFailure) _ref.read(crashReporterProvider).recordNonFatal(e, s, reason: 'tenant_delete');
      return Result.fail(f);
    }
  }

  static String _bucket(int n) => n == 0
      ? '0'
      : n <= 10
          ? '1-10'
          : n <= 50
              ? '11-50'
              : '50+';
}
