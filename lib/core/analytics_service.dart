import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// No personal data, no exact amounts (LLD 16).
abstract class AnalyticsService {
  void log(String event, [Map<String, Object> params = const {}]);
}

class FirebaseAnalyticsService implements AnalyticsService {
  @override
  void log(String event, [Map<String, Object> params = const {}]) {
    // Analytics only accepts String/num params; convert bools.
    final p = params.map((k, v) => MapEntry(k, v is bool ? (v ? 'true' : 'false') : v));
    FirebaseAnalytics.instance.logEvent(name: event, parameters: p).ignore();
  }
}

class NoopAnalyticsService implements AnalyticsService {
  final events = <(String, Map<String, Object>)>[];
  @override
  void log(String event, [Map<String, Object> params = const {}]) {
    events.add((event, params));
    if (kDebugMode) debugPrint('analytics: $event $params');
  }
}
