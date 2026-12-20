import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/failure_mapper.dart';
import '../../../core/failures.dart';
import '../../../core/phone.dart';
import '../../../core/validators.dart';
import '../data/auth_repository.dart';

sealed class AuthFlowState {
  const AuthFlowState();
}

class AuthIdle extends AuthFlowState {
  const AuthIdle({this.phone10 = '', this.error});
  final String phone10;
  final String? error;
}

class AuthSending extends AuthFlowState {
  const AuthSending(this.phone10);
  final String phone10;
}

class AuthCodeSent extends AuthFlowState {
  const AuthCodeSent({
    required this.phone10,
    required this.verificationId,
    required this.resendToken,
    required this.resendAvailableAt,
    this.verifying = false,
    this.error,
  });
  final String phone10;
  final String verificationId;
  final int? resendToken;
  final DateTime resendAvailableAt;
  final bool verifying;
  final String? error;

  AuthCodeSent copyWith({bool? verifying, String? error, bool clearError = false}) => AuthCodeSent(
        phone10: phone10,
        verificationId: verificationId,
        resendToken: resendToken,
        resendAvailableAt: resendAvailableAt,
        verifying: verifying ?? this.verifying,
        error: clearError ? null : (error ?? this.error),
      );
}

class AuthDone extends AuthFlowState {
  const AuthDone();
}

final authControllerProvider = NotifierProvider<AuthController, AuthFlowState>(AuthController.new);

class AuthController extends Notifier<AuthFlowState> {
  static const resendDelay = Duration(seconds: 30);

  @override
  AuthFlowState build() => const AuthIdle();

  String get _phone => switch (state) {
        AuthIdle(:final phone10) => phone10,
        AuthSending(:final phone10) => phone10,
        AuthCodeSent(:final phone10) => phone10,
        AuthDone() => '',
      };

  Future<void> sendOtp(String rawPhone) async {
    final err = Validators.loginMobile(rawPhone);
    if (err != null) {
      state = AuthIdle(phone10: rawPhone, error: err);
      return;
    }
    await _send(normalizeIndianMobile(rawPhone)!, resendToken: null);
  }

  Future<void> resendOtp() async {
    final s = state;
    if (s is! AuthCodeSent || DateTime.now().isBefore(s.resendAvailableAt)) return;
    await _send(s.phone10, resendToken: s.resendToken);
  }

  Future<void> _send(String phone10, {required int? resendToken}) async {
    state = AuthSending(phone10);
    final analytics = ref.read(analyticsProvider);
    try {
      final r = await ref.read(authRepositoryProvider).sendOtp(phone10, resendToken: resendToken);
      analytics.log('otp_requested', {'is_resend': resendToken != null});
      switch (r) {
        case AutoVerified():
          analytics.log('login', {'method': 'phone', 'auto_verified': true});
          state = const AuthDone();
        case CodeSent(:final verificationId, resendToken: final token):
          state = AuthCodeSent(
            phone10: phone10,
            verificationId: verificationId,
            resendToken: token,
            resendAvailableAt: DateTime.now().add(resendDelay),
          );
      }
    } catch (e, s) {
      _report(e, s);
      state = AuthIdle(phone10: phone10, error: mapFailure(e).message);
    }
  }

  Future<void> verifyOtp(String code) async {
    final s = state;
    if (s is! AuthCodeSent || s.verifying) return;
    final err = Validators.otp(code);
    if (err != null) {
      state = s.copyWith(error: err);
      return;
    }
    state = s.copyWith(verifying: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).verifyOtp(s.verificationId, code);
      ref.read(analyticsProvider).log('login', {'method': 'phone', 'auto_verified': false});
      state = const AuthDone();
    } catch (e, st) {
      _report(e, st);
      state = s.copyWith(verifying: false, error: mapFailure(e).message);
    }
  }

  void changeNumber() => state = AuthIdle(phone10: _phone);

  void reset() => state = const AuthIdle();

  void _report(Object e, StackTrace s) {
    final code = e is FirebaseAuthException ? e.code : 'unknown';
    ref.read(analyticsProvider).log('otp_failed', {'reason': code});
    final f = mapFailure(e);
    if ((e is FirebaseAuthException && isReportableAuthCode(e.code)) || f is UnknownFailure) {
      ref.read(crashReporterProvider).recordNonFatal(e, s, reason: 'auth:$code');
    }
  }
}
