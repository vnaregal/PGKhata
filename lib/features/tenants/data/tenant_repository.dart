import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/background_writer.dart';
import '../../../core/crash_reporter.dart';
import '../../../core/date_only.dart';
import '../../../core/firestore_converters.dart';
import '../../../core/firestore_paths.dart';
import '../domain/tenant.dart';

class TenantRepository {
  TenantRepository(this._db, this._writer, this._crash);

  final FirebaseFirestore _db;
  final BackgroundWriter _writer;
  final CrashReporter _crash;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection(FsPaths.tenants(uid));

  /// Active and moved-out tenants.
  Stream<List<Tenant>> watchAll(String uid) => _col(uid).snapshots(includeMetadataChanges: true).map((s) {
        final out = <Tenant>[];
        for (final d in s.docs) {
          try {
            out.add(FsConvert.tenantFrom(d.id, d.data(), pending: d.metadata.hasPendingWrites));
          } catch (e, st) {
            _crash.recordNonFatal(e, st, reason: 'bad_doc:tenants');
          }
        }
        return out;
      });

  String add(String uid, TenantDraft d) {
    final ref = _col(uid).doc();
    final b = _db.batch();
    b.set(ref, {
      'name': d.name,
      'phone': d.phone,
      'roomId': d.roomId,
      'rentAmount': d.rentHistory.last.amount,
      'rentHistory': FsConvert.rentHistoryTo(d.rentHistory),
      'joiningDate': d.joiningDate.toIso(),
      'billingFrom': d.billingFrom.toKey(),
      'status': TenantStatus.active.firestoreValue,
      'moveOutDate': null,
      'lastRoomNumber': null,
      'lastRemindedAt': null,
      'createdAt': FsConvert.now,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'tenant_add');
    return ref.id;
  }

  void update(String uid, Tenant t) {
    final b = _db.batch();
    b.update(_col(uid).doc(t.id), {...FsConvert.tenantFields(t), 'updatedAt': FsConvert.now});
    _writer.commit(b, 'tenant_update');
  }

  /// L-8: phone clock, so "Reminded today" shows at once even offline.
  void setReminded(String uid, String tenantId, DateTime at) {
    final b = _db.batch();
    b.update(_col(uid).doc(tenantId), {'lastRemindedAt': Timestamp.fromDate(at), 'updatedAt': FsConvert.now});
    _writer.commit(b, 'tenant_reminded');
  }

  void moveOut(String uid, String tenantId, DateOnly date, String lastRoomNumber) {
    final b = _db.batch();
    b.update(_col(uid).doc(tenantId), {
      'status': TenantStatus.movedOut.firestoreValue,
      'moveOutDate': date.toIso(),
      'lastRoomNumber': lastRoomNumber,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'tenant_move_out');
  }

  void undoMoveOut(String uid, String tenantId, String roomId) {
    final b = _db.batch();
    b.update(_col(uid).doc(tenantId), {
      'status': TenantStatus.active.firestoreValue,
      'moveOutDate': null,
      'lastRoomNumber': null,
      'roomId': roomId,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'tenant_undo_move_out');
  }

  /// DPDP request: tenant + all its payments. Needs internet (L-10); awaited.
  /// Returns the number of payments deleted.
  Future<int> deletePermanently(String uid, String tenantId) async {
    final payments = _db.collection(FsPaths.payments(uid));
    var deleted = 0;
    while (true) {
      final page =
          await payments.where('tenantId', isEqualTo: tenantId).limit(450).get(const GetOptions(source: Source.server));
      if (page.docs.isEmpty) break;
      final b = _db.batch();
      for (final d in page.docs) {
        b.delete(d.reference);
      }
      await b.commit();
      deleted += page.docs.length;
    }
    await _col(uid).doc(tenantId).delete();
    return deleted;
  }
}
