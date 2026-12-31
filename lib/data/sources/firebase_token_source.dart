// lib/data/sources/firebase_token_source.dart

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../core/shared/utils/anonymous_auth.dart';
import 'auth_token_source.dart';

/// The user's token from Firebase Auth, the same for a guest and for one who
/// signed in. There is always a user: without one, a guest is signed in, which
/// needs the Anonymous provider on in the Firebase Console (Authentication →
/// Sign-in method).
class FirebaseTokenSource implements AuthTokenSource {
  /// [auth] is asked only once [isFirebaseReady]: touching it before throws.
  const FirebaseTokenSource({
    required bool Function() isFirebaseReady,
    required FirebaseAuth Function() auth,
    Future<bool> Function() signInGuest = ensureAnonymousSignIn,
  }) : _isFirebaseReady = isFirebaseReady,
       _auth = auth,
       _signInGuest = signInGuest;

  final bool Function() _isFirebaseReady;
  final FirebaseAuth Function() _auth;
  final Future<bool> Function() _signInGuest;

  /// The answers of Firebase that say the session is over for good.
  static const Set<String> _endedSession = {
    'user-disabled',
    'user-not-found',
    'user-token-expired',
    'invalid-user-token',
  };

  /// Firebase keeps the token and renews it by itself near its end, so this
  /// is a local read nearly every time.
  @override
  Future<String?> accessToken() => _token(isNew: false);

  @override
  Future<String?> refreshAccessToken() => _token(isNew: true);

  Future<String?> _token({required bool isNew}) async {
    if (!_isFirebaseReady()) return null;
    final auth = _auth();
    if (auth.currentUser == null && !await _signInGuest()) {
      throw const AuthTokenUnavailable('no guest could be signed in');
    }
    try {
      return await auth.currentUser?.getIdToken(isNew);
    } on FirebaseException catch (error, stackTrace) {
      if (_endedSession.contains(error.code)) {
        await auth.signOut();
        return null;
      }
      Error.throwWithStackTrace(AuthTokenUnavailable(error.code), stackTrace);
    } on PlatformException catch (error, stackTrace) {
      Error.throwWithStackTrace(AuthTokenUnavailable(error.code), stackTrace);
    }
  }
}
