import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/background_writer.dart';
import '../../../core/crash_reporter.dart';
import '../../../core/firestore_converters.dart';
import '../../../core/firestore_paths.dart';
import '../../../core/month_key.dart';
import '../domain/payment.dart';

class PaymentRepository {
  PaymentRepository(this._db, this._writer, this._crash);

  final FirebaseFirestore _db;
  final BackgroundWriter _writer;
  final CrashReporter _crash;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection(FsPaths.payments(uid));

  List<Payment> _parse(QuerySnapshot<Map<String, dynamic>> s) {
    final out = <Payment>[];
    for (final d in s.docs) {
      try {
        out.add(FsConvert.paymentFrom(d.id, d.data(), pending: d.metadata.hasPendingWrites));
      } catch (e, st) {
        _crash.recordNonFatal(e, st, reason: 'bad_doc:payments');
      }
    }
    return out;
  }

  Stream<List<Payment>> watchMonth(String uid, MonthKey m) =>
      _col(uid).where('month', isEqualTo: m.toKey()).snapshots(includeMetadataChanges: true).map(_parse);

  /// Uses the composite index (tenantId ASC, month DESC).
  Stream<List<Payment>> watchTenant(String uid, String tenantId) => _col(uid)
      .where('tenantId', isEqualTo: tenantId)
      .orderBy('month', descending: true)
      .snapshots(includeMetadataChanges: true)
      .map(_parse);

  /// For L-13 and move-out checks; reads the local cache only.
  Future<List<Payment>> tenantPaymentsFromCache(String uid, String tenantId) async {
    try {
      final s = await _col(uid).where('tenantId', isEqualTo: tenantId).get(const GetOptions(source: Source.cache));
      return _parse(s);
    } on FirebaseException {
      return const [];
    }
  }

  String add(String uid, PaymentDraft d) {
    final ref = _col(uid).doc();
    final b = _db.batch();
    b.set(ref, {
      'tenantId': d.tenantId,
      'month': d.month.toKey(),
      'amount': d.amount,
      'paidOn': d.paidOn.toIso(),
      'mode': d.mode.firestoreValue,
      'note': d.note,
      'createdAt': FsConvert.now,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'payment_add');
    return ref.id;
  }

  /// L-12: only amount, date, mode and note can change.
  void update(String uid, Payment p) {
    final b = _db.batch();
    b.update(_col(uid).doc(p.id), {
      'amount': p.amount,
      'paidOn': p.paidOn.toIso(),
      'mode': p.mode.firestoreValue,
      'note': p.note,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'payment_update');
  }

  void delete(String uid, String paymentId) {
    final b = _db.batch();
    b.delete(_col(uid).doc(paymentId));
    _writer.commit(b, 'payment_delete');
  }
}
