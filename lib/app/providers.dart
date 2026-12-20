import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analytics_service.dart';
import '../core/background_writer.dart';
import '../core/clock.dart';
import '../core/crash_reporter.dart';
import '../core/date_only.dart';
import '../core/failures.dart';
import '../core/month_key.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/owner/data/owner_repository.dart';
import '../features/owner/domain/owner.dart';
import '../features/reminders/data/message_launcher.dart';
import '../features/reminders/domain/reminder_builder.dart';
import '../features/rent/data/payment_repository.dart';
import '../features/rent/domain/rent_calculator.dart';
import '../features/rooms/data/room_repository.dart';
import '../features/rooms/domain/occupancy_calculator.dart';
import '../features/tenants/data/tenant_repository.dart';
import '../features/tenants/domain/tenant_rules.dart';
import 'flavor.dart';

// ---------- environment ----------
final flavorProvider = Provider<Flavor>((ref) => Flavor.dev);
final clockProvider = Provider<Clock>((ref) => const SystemClock());

// ---------- SDKs and services (overridden in bootstrap / tests) ----------
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final crashReporterProvider = Provider<CrashReporter>((ref) => DebugCrashReporter());
final analyticsProvider = Provider<AnalyticsService>((ref) => NoopAnalyticsService());
final messageLauncherProvider = Provider<MessageLauncher>((ref) => const UrlMessageLauncher());

final backgroundWriterProvider = Provider<BackgroundWriter>((ref) {
  final w = BackgroundWriter(ref.watch(crashReporterProvider));
  ref.onDispose(w.dispose);
  return w;
});

/// Background write errors (LLD 8.1), shown as snackbars by the shell.
final syncErrorsProvider = StreamProvider<AppFailure>((ref) => ref.watch(backgroundWriterProvider).errors);

// ---------- repositories ----------
final authRepositoryProvider =
    Provider((ref) => AuthRepository(ref.watch(firebaseAuthProvider), ref.watch(firestoreProvider)));
final ownerRepositoryProvider = Provider((ref) => OwnerRepository(
    ref.watch(firestoreProvider), ref.watch(backgroundWriterProvider), ref.watch(crashReporterProvider)));
final roomRepositoryProvider = Provider((ref) => RoomRepository(
    ref.watch(firestoreProvider), ref.watch(backgroundWriterProvider), ref.watch(crashReporterProvider)));
final tenantRepositoryProvider = Provider((ref) => TenantRepository(
    ref.watch(firestoreProvider), ref.watch(backgroundWriterProvider), ref.watch(crashReporterProvider)));
final paymentRepositoryProvider = Provider((ref) => PaymentRepository(
    ref.watch(firestoreProvider), ref.watch(backgroundWriterProvider), ref.watch(crashReporterProvider)));

// ---------- domain services ----------
final rentCalculatorProvider = Provider((ref) => const RentCalculator());
final occupancyCalculatorProvider = Provider((ref) => const OccupancyCalculator());
final reminderBuilderProvider = Provider((ref) => const ReminderBuilder());
final tenantRulesProvider = Provider((ref) => const TenantRules());

// ---------- auth + owner ----------
final authStateProvider = StreamProvider<User?>((ref) => ref.watch(authRepositoryProvider).authStateChanges());

final uidProvider = Provider<String?>((ref) => ref.watch(authStateProvider).valueOrNull?.uid);

final ownerProvider = StreamProvider<OwnerSnapshot>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(ownerRepositoryProvider).watch(uid);
});

/// The loaded owner, or null while loading / missing.
final ownerValueProvider = Provider<Owner?>((ref) => ref.watch(ownerProvider).valueOrNull?.owner);

// ---------- today / current month ----------

/// Today's local date; refreshed when the app resumes and at local midnight,
/// so a phone left open overnight rolls over to the new month (HLD 5.4).
class TodayNotifier extends Notifier<DateOnly> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  DateOnly build() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() {
      binding.removeObserver(this);
      _timer?.cancel();
    });
    _scheduleMidnight();
    return ref.watch(clockProvider).today();
  }

  void _scheduleMidnight() {
    _timer?.cancel();
    final now = ref.read(clockProvider).now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _timer = Timer(next.difference(now), refresh);
  }

  void refresh() {
    final t = ref.read(clockProvider).today();
    if (t != state) state = t;
    _scheduleMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DateOnly>(TodayNotifier.new);
final currentMonthProvider = Provider<MonthKey>((ref) => ref.watch(todayProvider).monthKey);
