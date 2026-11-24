import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'store.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OtpType;

/// Firebase proves phone ownership; Supabase remains the buyer's account.
class FirebasePhone {
  ConfirmationResult? _web;
  String? _verificationId;
  PhoneAuthCredential? _automatic;
  String _number = '';
  int _attempt = 0;
  Future<FirebaseAuth> _auth() async {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        !const bool.fromEnvironment(
          'IOS_FIREBASE_AVAILABLE',
          defaultValue: true,
        )) {
      throw FirebaseAuthException(
        code: 'operation-not-allowed',
        message:
            'Phone authentication needs the iOS Firebase configuration. Use email sign-in for this test build.',
      );
    }
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
            ? null
            : const FirebaseOptions(
                apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
                appId: kIsWeb
                    ? String.fromEnvironment('FIREBASE_WEB_APP_ID')
                    : String.fromEnvironment('FIREBASE_APP_ID'),
                messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
                projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
                authDomain: 'zibaexpress.firebaseapp.com',
              ),
      );
    }
    return FirebaseAuth.instance;
  }

  Future<void> send(String number) async {
    final attempt = ++_attempt;
    final auth = await _auth();
    _number = number;
    _automatic = null;
    _verificationId = null;
    if (kIsWeb) {
      _web = await auth.signInWithPhoneNumber(number);
      return;
    }
    final ready = Completer<void>();
    await auth.verifyPhoneNumber(
      phoneNumber: number,
      verificationCompleted: (credential) {
        if (attempt != _attempt) return;
        _automatic = credential;
        if (!ready.isCompleted) ready.complete();
      },
      verificationFailed: (error) {
        if (attempt != _attempt) return;
        if (!ready.isCompleted) ready.completeError(error);
      },
      codeSent: (id, token) {
        if (attempt != _attempt) return;
        _verificationId = id;
        if (!ready.isCompleted) ready.complete();
      },
      codeAutoRetrievalTimeout: (id) {
        if (attempt != _attempt) return;
        _verificationId = id;
        if (!ready.isCompleted) ready.complete();
      },
    );
    await ready.future.timeout(const Duration(seconds: 90));
  }

  Future<UserCredential> _credential(FirebaseAuth auth, String code) async {
    return kIsWeb
        ? await _web!.confirm(code)
        : await auth.signInWithCredential(
            _automatic ??
                PhoneAuthProvider.credential(
                  verificationId: _verificationId!,
                  smsCode: code,
                ),
          );
  }

  bool get canAutoConfirm => _automatic != null;
  Future<void> signIn(
    String code, {
    required bool signup,
    required String name,
    String? password,
    bool resetPassword = false,
  }) async {
    final auth = await _auth();
    try {
      final proof = await _credential(auth, code);
      if (proof.user?.phoneNumber != _number) {
        throw StateError('Phone mismatch');
      }
      final token = await proof.user!.getIdToken(true);
      final response = await db.functions.invoke(
        'firebase-buyer-login',
        body: {
          'idToken': token,
          'mode': resetPassword
              ? 'reset_password'
              : (signup ? 'signup' : 'signin'),
          'password': ?password,
          'name': name.trim(),
        },
      );
      final hash = response.data['token_hash'] as String;
      await db.auth.verifyOTP(tokenHash: hash, type: OtpType.magiclink);
    } finally {
      await auth.signOut();
    }
  }

  Future<void> confirm(String code) async {
    final owner = db.auth.currentUser?.id;
    if (owner == null) throw StateError('Sign in first');
    final auth = await _auth();
    try {
      final result = await _credential(auth, code);
      if (result.user?.phoneNumber != _number ||
          db.auth.currentUser?.id != owner) {
        throw StateError('Verification does not match this account');
      }
      final token = await result.user!.getIdToken(true);
      if (db.auth.currentUser?.id != owner) {
        throw StateError('Account changed during verification');
      }
      final response = await db.functions.invoke(
        'verify-firebase-phone',
        body: {'idToken': token},
      );
      if (response.status != 200) {
        throw StateError('Unable to save verification');
      }
      await db.auth.refreshSession();
      await db.auth.getUser();
    } finally {
      await auth.signOut();
    }
  }
}
