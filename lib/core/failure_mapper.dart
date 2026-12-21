import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';

import 'failures.dart';

/// Maps SDK exceptions to [AppFailure] (LLD 15).
AppFailure mapFailure(Object e) {
  if (e is AppFailure) return e;
  if (e is FirebaseAuthException) return AuthFailure(e.code, authMessage(e.code));
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return const PermissionFailure();
      case 'unavailable':
      case 'deadline-exceeded':
        return const NetworkFailure();
      case 'not-found':
        return const NotFoundFailure();
      case 'resource-exhausted':
        return const QuotaFailure();
    }
    return UnknownFailure(e);
  }
  if (e is SocketException || e is TimeoutException) return const NetworkFailure();
  if (e is PlatformException) return UnknownFailure(e);
  return UnknownFailure(e);
}

String authMessage(String code) => switch (code) {
      'invalid-phone-number' => 'This mobile number doesn\'t look right.',
      'invalid-verification-code' => 'Wrong OTP. Please check and try again.',
      'session-expired' || 'code-expired' => 'This OTP has expired. Tap Resend.',
      'too-many-requests' => 'Too many attempts. Please wait a few minutes and try again.',
      'quota-exceeded' => 'We couldn\'t send the OTP right now. Please try again later.',
      'network-request-failed' => 'No internet. Connect and try again.',
      'app-not-authorized' ||
      'missing-client-identifier' ||
      'captcha-check-failed' ||
      'invalid-app-credential' =>
        'Couldn\'t verify this app. Update PG Khata from the Play Store.',
      'user-disabled' => 'This account has been disabled.',
      'operation-not-allowed' => 'Phone login isn\'t available right now. Please try again later.',
      _ => kDebugMode ? 'Something went wrong ($code). Please try again.' : 'Something went wrong. Please try again.',
    };

/// Auth codes worth reporting to Crashlytics as non-fatal.
bool isReportableAuthCode(String code) => const {
      'quota-exceeded',
      'app-not-authorized',
      'missing-client-identifier',
      'captcha-check-failed',
      'invalid-app-credential',
    }.contains(code);
