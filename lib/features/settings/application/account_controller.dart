import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/failure_mapper.dart';
import '../../../core/failures.dart';
import '../../../core/firestore_paths.dart';
import '../../../core/result.dart';
import '../../subscription/application/subscription_providers.dart';

final accountControllerProvider = Provider((ref) => AccountController(ref));

/// Account deletion (D-5, L-10, L-11). The caller re-verifies the OTP first,
/// then calls [deleteAllData]. Commits are awaited: this flow is online-only.
class AccountController {
  AccountController(this._ref);
  final Ref _ref;

  Future<bool> hasInternet() async {
    final uid = _ref.read(uidProvider);
    if (uid == null) return false;
    try {
      await _ref.read(ownerRepositoryProvider).existsOnServer(uid).timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Result<void>> deleteAllData({void Function(int deleted)? onProgress}) async {
    final uid = _ref.read(uidProvider);
    if (uid == null) return const Result.fail(BusinessRuleFailure(BusinessRule.notSignedIn));
    final db = _ref.read(firestoreProvider);
    var deleted = 0;
    try {
      await _ref.read(subscriptionRepositoryProvider).deleteEntitlementNow(uid);
      for (final path in [FsPaths.payments(uid), FsPaths.tenants(uid), FsPaths.rooms(uid)]) {
        while (true) {
          final page = await db.collection(path).limit(450).get(const GetOptions(source: Source.server));
          if (page.docs.isEmpty) break;
          final b = db.batch();
          for (final d in page.docs) {
            b.delete(d.reference);
          }
          await b.commit();
          deleted += page.docs.length;
          onProgress?.call(deleted);
        }
      }
      await _ref.read(ownerRepositoryProvider).deleteNow(uid);
      _ref.read(analyticsProvider).log('account_deleted');
      await _ref.read(authRepositoryProvider).deleteUser();
      return const Result.ok(null);
    } catch (e, s) {
      final f = mapFailure(e);
      _ref.read(crashReporterProvider).recordNonFatal(e, s, reason: 'account_delete');
      return Result.fail(f);
    }
  }
}
