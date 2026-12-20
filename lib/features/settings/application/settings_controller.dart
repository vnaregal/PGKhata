import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../core/validators.dart';
import '../../rent/application/rent_providers.dart';

final settingsControllerProvider = Provider((ref) => SettingsController(ref));

class SettingsController {
  SettingsController(this._ref);
  final Ref _ref;

  /// First-time setup (FR-AUTH-02).
  Result<void> completeSetup(String pgName, int? dueDay) {
    final user = _ref.read(authRepositoryProvider).currentUser;
    if (user == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final e = <String, String>{};
    final n = Validators.pgName(pgName);
    if (n != null) e['pgName'] = n;
    final d = Validators.dueDay(dueDay);
    if (d != null) e['dueDay'] = d;
    if (e.isNotEmpty) return Result.fail(ValidationFailure(e));
    _ref
        .read(ownerRepositoryProvider)
        .create(user.uid, phoneE164: user.phoneNumber ?? '', pgName: pgName.trim(), dueDay: dueDay!);
    _ref.read(analyticsProvider).log('setup_complete', {'due_day': dueDay});
    return const Result.ok(null);
  }

  /// FR-AUTH-04: writes only changed fields.
  Result<bool> save({required String pgName, required int? dueDay, required String template}) {
    final uid = _ref.read(uidProvider);
    final owner = _ref.read(ownerValueProvider);
    if (uid == null || owner == null) return const Result.fail(BusinessRuleFailure(BusinessRule.ownerMissing));
    final e = <String, String>{};
    final n = Validators.pgName(pgName);
    if (n != null) e['pgName'] = n;
    final d = Validators.dueDay(dueDay);
    if (d != null) e['dueDay'] = d;
    final t = Validators.reminderTemplate(template);
    if (t != null) e['template'] = t;
    if (e.isNotEmpty) return Result.fail(ValidationFailure(e));

    final name = pgName.trim();
    final tpl = template.trim();
    final nameChanged = name != owner.pgName;
    final dayChanged = dueDay != owner.rentDueDay;
    final tplChanged = tpl != owner.reminderTemplate;
    if (!nameChanged && !dayChanged && !tplChanged) return const Result.ok(false);
    _ref.read(ownerRepositoryProvider).update(uid,
        pgName: nameChanged ? name : null, dueDay: dayChanged ? dueDay : null, template: tplChanged ? tpl : null);
    _ref.read(analyticsProvider).log(
        'settings_saved', {'template_changed': tplChanged, 'due_day_changed': dayChanged, 'name_changed': nameChanged});
    return const Result.ok(true);
  }

  /// Waits up to 5 s for pending writes. Returns true when all are synced.
  Future<bool> waitForSync() async {
    if (_ref.read(pendingWritesProvider) == 0) return true;
    try {
      await _ref.read(firestoreProvider).waitForPendingWrites().timeout(const Duration(seconds: 5));
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<void> logout({required bool hadPending}) async {
    _ref.read(analyticsProvider).log('logout', {'had_pending': hadPending});
    await _ref.read(authRepositoryProvider).signOut();
  }
}
