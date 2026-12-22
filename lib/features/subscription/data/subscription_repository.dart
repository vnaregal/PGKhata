import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/crash_reporter.dart';
import '../../../core/firestore_converters.dart';
import '../../../core/firestore_paths.dart';
import '../domain/subscription.dart';

/// Reads the subscription switch and the owner's plan. The app never writes
/// either one; security rules refuse it.
class SubscriptionRepository {
  SubscriptionRepository(this._db, this._crash);

  final FirebaseFirestore _db;
  final CrashReporter _crash;

  Stream<SubscriptionConfig> watchConfig() =>
      _db.doc(FsPaths.appConfig).snapshots().map((s) => FsConvert.subscriptionConfigFrom(s.data()));

  /// Null when the owner has never had a paid plan. A record that can't be read
  /// is an error, not "Free", so a paying owner is never blocked by it.
  Stream<Entitlement?> watchEntitlement(String uid) => _db.doc(FsPaths.entitlement(uid)).snapshots().map((s) {
        final d = s.data();
        if (d == null) return null;
        try {
          return FsConvert.entitlementFrom(d);
        } catch (e, st) {
          _crash.recordNonFatal(e, st, reason: 'bad_doc:entitlements');
          rethrow;
        }
      });

  /// Online-only; awaited (account deletion).
  Future<void> deleteEntitlementNow(String uid) => _db.doc(FsPaths.entitlement(uid)).delete();
}
