// lib/core/admob/utils/logger_screen_event.dart
import 'dart:developer';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Logs screen-view analytics events.
///
/// NOTE: uses Firebase Analytics. Firebase wiring is OUT of scope for the
/// base ads template — run `/setup-firebase` first, or replace the body with
/// your own analytics sink (the call sites only need [sendLog]).
class LoggerScreenEvent {
  LoggerScreenEvent._privateConstructor();

  static final LoggerScreenEvent instance =
      LoggerScreenEvent._privateConstructor();

  Future<void> sendLog(String route) async {
    if (kDebugMode) {
      log('[screen_view] sendLog with $route');
    }
    await FirebaseAnalytics.instance.logScreenView(
      screenName: route,
      screenClass: route,
    );
  }
}
