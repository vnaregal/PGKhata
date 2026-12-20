import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app/app.dart';
import 'app/flavor.dart';
import 'app/providers.dart';
import 'core/analytics_service.dart';
import 'core/crash_reporter.dart';

/// `--dart-define=USE_EMULATOR=true` (dev only) connects to the local
/// Auth (:9099) and Firestore (:8080) emulators.
const _useEmulator = bool.fromEnvironment('USE_EMULATOR');

Future<void> bootstrap(Flavor flavor, FirebaseOptions options) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: options);

  await FirebaseAppCheck.instance.activate(
    androidProvider: flavor.isProd ? AndroidProvider.playIntegrity : AndroidProvider.debug,
  );

  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  if (_useEmulator && !flavor.isProd) {
    const host = '10.0.2.2'; // Android emulator -> host machine
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  }

  final crashlyticsOn = flavor.isProd && !kDebugMode;
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(crashlyticsOn);
  if (crashlyticsOn) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s, fatal: true);
      return true;
    };
    FirebaseCrashlytics.instance.setCustomKey('flavor', flavor.name);
  }

  Intl.defaultLocale = 'en_IN';
  await initializeDateFormatting('en_IN');

  runApp(ProviderScope(
    overrides: [
      flavorProvider.overrideWithValue(flavor),
      crashReporterProvider.overrideWithValue(crashlyticsOn ? FirebaseCrashReporter() : DebugCrashReporter()),
      analyticsProvider.overrideWithValue(FirebaseAnalyticsService()),
    ],
    child: const PgKhataApp(),
  ));
}
