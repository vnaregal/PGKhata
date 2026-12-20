import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/background_writer.dart';
import '../../../core/crash_reporter.dart';
import '../../../core/firestore_converters.dart';
import '../../../core/firestore_paths.dart';
import '../domain/room.dart';

class RoomRepository {
  RoomRepository(this._db, this._writer, this._crash);

  final FirebaseFirestore _db;
  final BackgroundWriter _writer;
  final CrashReporter _crash;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection(FsPaths.rooms(uid));

  Stream<List<Room>> watchAll(String uid) => _col(uid).snapshots(includeMetadataChanges: true).map((s) {
        final out = <Room>[];
        for (final d in s.docs) {
          try {
            out.add(FsConvert.roomFrom(d.id, d.data(), pending: d.metadata.hasPendingWrites));
          } catch (e, st) {
            _crash.recordNonFatal(e, st, reason: 'bad_doc:rooms');
          }
        }
        return out;
      });

  String add(String uid, {required String roomNumber, required int totalBeds}) {
    final ref = _col(uid).doc();
    final b = _db.batch();
    b.set(ref, {
      'roomNumber': roomNumber,
      'roomKey': roomKeyOf(roomNumber),
      'totalBeds': totalBeds,
      'createdAt': FsConvert.now,
      'updatedAt': FsConvert.now,
    });
    _writer.commit(b, 'room_add');
    return ref.id;
  }

  void update(String uid, Room room) {
    final b = _db.batch();
    b.update(_col(uid).doc(room.id), {...FsConvert.roomFields(room), 'updatedAt': FsConvert.now});
    _writer.commit(b, 'room_update');
  }

  void delete(String uid, String roomId) {
    final b = _db.batch();
    b.delete(_col(uid).doc(roomId));
    _writer.commit(b, 'room_delete');
  }
}
