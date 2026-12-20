import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../core/validators.dart';
import '../domain/room.dart';
import 'room_providers.dart';

final roomControllerProvider = Provider((ref) => RoomController(ref));

class RoomController {
  RoomController(this._ref);
  final Ref _ref;

  String? get _uid => _ref.read(uidProvider);
  List<RoomOccupancy> get _occ => _ref.read(roomOccupancyProvider).valueOrNull ?? const [];

  Map<String, String> _validate(String number, int? beds, {String? excludeId}) {
    final errors = <String, String>{};
    final nErr = Validators.roomNumber(number);
    if (nErr != null) {
      errors['roomNumber'] = nErr;
    } else {
      final key = roomKeyOf(number);
      final dup = _occ.any((o) => o.room.roomKey == key && o.room.id != excludeId);
      if (dup) errors['roomNumber'] = 'Room ${number.trim()} already exists.';
    }
    final bErr = Validators.totalBeds(beds);
    if (bErr != null) errors['totalBeds'] = bErr;
    return errors;
  }

  Result<String> addRoom(String number, int? beds) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final errors = _validate(number, beds);
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));
    final id = _ref.read(roomRepositoryProvider).add(uid, roomNumber: number.trim(), totalBeds: beds!);
    _ref.read(analyticsProvider).log('room_added', {'beds': beds});
    return Result.ok(id);
  }

  Result<void> updateRoom(String roomId, String number, int? beds) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final occ = _occ.where((o) => o.room.id == roomId).firstOrNull;
    if (occ == null) return const Result.fail(BusinessRuleFailure(BusinessRule.roomNotFound));
    final errors = _validate(number, beds, excludeId: roomId);
    if (errors.isEmpty && beds! < occ.occupied) {
      errors['totalBeds'] = '${occ.occupied} tenants stay here. Move someone out first.';
    }
    if (errors.isNotEmpty) return Result.fail(ValidationFailure(errors));
    _ref.read(roomRepositoryProvider).update(uid, occ.room.copyWith(roomNumber: number.trim(), totalBeds: beds));
    _ref.read(analyticsProvider).log('room_updated', {'beds_changed': beds != occ.room.totalBeds});
    return const Result.ok(null);
  }

  Result<void> deleteRoom(String roomId) {
    final uid = _uid;
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final occ = _occ.where((o) => o.room.id == roomId).firstOrNull;
    if (occ == null) return const Result.fail(BusinessRuleFailure(BusinessRule.roomNotFound));
    if (occ.occupied > 0) return const Result.fail(BusinessRuleFailure(BusinessRule.roomHasTenants));
    _ref.read(roomRepositoryProvider).delete(uid, roomId);
    _ref.read(analyticsProvider).log('room_deleted');
    return const Result.ok(null);
  }
}
