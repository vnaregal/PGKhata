import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Thin wrapper so tests and the dev flavor can run without Crashlytics.
/// Never pass names, phone numbers, amounts or document contents here.
abstract class CrashReporter {
  void recordNonFatal(Object error, StackTrace? stack, {required String reason});
  void setKey(String key, Object value);
}

class FirebaseCrashReporter implements CrashReporter {
  @override
  void recordNonFatal(Object error, StackTrace? stack, {required String reason}) {
    FirebaseCrashlytics.instance.recordError(error, stack, reason: reason, fatal: false);
  }

  @override
  void setKey(String key, Object value) => FirebaseCrashlytics.instance.setCustomKey(key, value);
}

class DebugCrashReporter implements CrashReporter {
  @override
  void recordNonFatal(Object error, StackTrace? stack, {required String reason}) {
    debugPrint('non-fatal [$reason]: $error');
  }

  @override
  void setKey(String key, Object value) {}
}
