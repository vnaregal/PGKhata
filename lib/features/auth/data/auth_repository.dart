import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

sealed class PhoneVerification {
  const PhoneVerification();
}

class AutoVerified extends PhoneVerification {
  const AutoVerified(this.user);
  final User user;
}

class CodeSent extends PhoneVerification {
  const CodeSent(this.verificationId, this.resendToken);
  final String verificationId;
  final int? resendToken;
}

class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Wraps verifyPhoneNumber's callbacks into one Future.
  Future<PhoneVerification> sendOtp(String phone10, {int? resendToken}) {
    final done = Completer<PhoneVerification>();
    _auth.verifyPhoneNumber(
      phoneNumber: '+91$phone10',
      forceResendingToken: resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) async {
        try {
          final res = await _signInOrReauth(cred);
          if (!done.isCompleted) done.complete(AutoVerified(res));
        } catch (e) {
          if (!done.isCompleted) done.completeError(e);
        }
      },
      verificationFailed: (e) {
        if (!done.isCompleted) done.completeError(e);
      },
      codeSent: (id, token) {
        if (!done.isCompleted) done.complete(CodeSent(id, token));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return done.future;
  }

  Future<User> _signInOrReauth(PhoneAuthCredential cred) async {
    final u = _auth.currentUser;
    if (u != null) {
      final r = await u.reauthenticateWithCredential(cred);
      return r.user!;
    }
    final r = await _auth.signInWithCredential(cred);
    return r.user!;
  }

  Future<User> verifyOtp(String verificationId, String code) async {
    final cred = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code);
    return _signInOrReauth(cred);
  }

  /// Signs out and clears the local cache so the next person on the phone
  /// cannot see the data (HLD 7).
  Future<void> signOut() async {
    await _auth.signOut();
    await _clearCache();
  }

  Future<void> deleteUser() async {
    await _auth.currentUser?.delete();
    await _clearCache();
  }

  Future<void> _clearCache() async {
    try {
      await _db.terminate();
      await _db.clearPersistence();
    } catch (_) {
      // Best effort; a fresh app start re-creates the instance.
    }
  }
}
