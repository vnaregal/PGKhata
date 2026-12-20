import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'crash_reporter.dart';
import 'failure_mapper.dart';
import 'failures.dart';

/// Offline-safe write pattern (LLD 8.1).
///
/// Firestore write futures complete only when the server confirms, which never
/// happens offline. So we apply the batch (local cache updates at once) and do
/// not await it. Errors arrive later and are pushed to [errors].
class BackgroundWriter {
  BackgroundWriter(this._crash);

  final CrashReporter _crash;
  final _errors = StreamController<AppFailure>.broadcast();

  Stream<AppFailure> get errors => _errors.stream;

  void commit(WriteBatch batch, String opName) {
    batch.commit().catchError((Object e, StackTrace s) {
      _crash.recordNonFatal(e, s, reason: 'commit_failed:$opName');
      _errors.add(mapFailure(e));
    });
  }

  void dispose() => _errors.close();
}
