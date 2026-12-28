// lib/core/shared/utils/firebase_log.dart
//
// Debug-mode-only logger for Firebase boot / RC / Crashlytics wiring.
// Format: `[Firebase][<section>] <message>`. Silent in release so we
// don't leak project ids or app ids to production logcat / console.

import 'package:flutter/foundation.dart';

/// Prints `[Firebase][section] message` in debug builds; nothing in release.
void fbLog(String section, String message) {
  if (!kDebugMode) return;
  debugPrint('[Firebase][$section] $message');
}
