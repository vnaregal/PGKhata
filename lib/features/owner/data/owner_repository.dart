import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/background_writer.dart';
import '../../../core/crash_reporter.dart';
import '../../../core/firestore_converters.dart';
import '../../../core/firestore_paths.dart';
import '../domain/owner.dart';

class OwnerRepository {
  OwnerRepository(this._db, this._writer, this._crash);

  final FirebaseFirestore _db;
  final BackgroundWriter _writer;
  final CrashReporter _crash;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.doc(FsPaths.owner(uid));

  Stream<OwnerSnapshot> watch(String uid) => _doc(uid).snapshots(includeMetadataChanges: true).map((s) {
        Owner? owner;
        if (s.exists) {
          try {
            owner = FsConvert.ownerFrom(s.id, s.data()!);
          } catch (e, st) {
            _crash.recordNonFatal(e, st, reason: 'bad_doc:owners');
          }
        }
        return OwnerSnapshot(
          owner: owner,
          fromCache: s.metadata.isFromCache,
          hasPendingWrites: s.metadata.hasPendingWrites,
        );
      });

  Future<bool> existsOnServer(String uid) async =>
      (await _doc(uid).get(const GetOptions(source: Source.server))).exists;

  void create(String uid, {required String phoneE164, required String pgName, required int dueDay}) {
    final b = _db.batch();
    b.set(_doc(uid), {
      'phone': phoneE164,
      'pgName': pgName,
      'rentDueDay': dueDay,
      'reminderTemplate': kDefaultReminderTemplate,
      'schemaVersion': kSchemaVersion,
      'createdAt': FsConvert.now,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'owner_create');
  }

  void update(String uid, {String? pgName, int? dueDay, String? template}) {
    final b = _db.batch();
    b.update(_doc(uid), {
      if (pgName != null) 'pgName': pgName,
      if (dueDay != null) 'rentDueDay': dueDay,
      if (template != null) 'reminderTemplate': template,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'owner_update');
  }

  /// Online-only; awaited (account deletion).
  Future<void> deleteNow(String uid) => _doc(uid).delete();
}
