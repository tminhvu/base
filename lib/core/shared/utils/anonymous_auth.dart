// lib/core/shared/utils/anonymous_auth.dart
//
// Anonymous sign-in for Firestore writes — security rules should require
// `request.auth != null` to block REST spam with the bare API key. Completely
// silent for the user: no dialog, no credentials; the random UID persists
// across launches (reinstall → new UID; the iOS keychain may keep it).
//
// Lazy + cached: `currentUser != null` returns immediately, so only the first
// call per install touches the network. Each Firebase project must enable the
// Anonymous provider (Authentication → Sign-in method); otherwise sign-in
// throws `operation-not-allowed`.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Separate bound for sign-in so a caller's total wait (it already has its
/// own write timeout) doesn't double when offline.
const Duration _kSignInTimeout = Duration(seconds: 3);

/// Ensures an (anonymous) auth session exists before a Firestore write.
/// Returns `true` if signed in (already or just now), `false` on failure —
/// the caller should still attempt the write; a permission-denied error then
/// flows through that service's normal error path.
Future<bool> ensureAnonymousSignIn() async {
  final auth = FirebaseAuth.instance;
  if (auth.currentUser != null) {
    return true;
  }
  try {
    await auth.signInAnonymously().timeout(_kSignInTimeout);
    return true;
  } on Object catch (e) {
    // `operation-not-allowed` = Anonymous provider not enabled in Console.
    debugPrint('[ensureAnonymousSignIn] fail: $e');
    return false;
  }
}
