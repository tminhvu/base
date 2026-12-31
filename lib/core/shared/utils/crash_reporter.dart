// lib/core/shared/utils/crash_reporter.dart
//
// Classifies errors as recoverable (non-fatal for Crashlytics) vs
// non-recoverable (fatal). Recoverable = transient network / IO
// conditions we expect in the wild. Marking these fatal pollutes the
// crash-free-users metric and drowns real crashes.
//
// Consumed by AppConfig's global error handlers, AppBlocObserver and
// runZonedGuarded in main_dev.dart / main_prod.dart.

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../exceptions/error_text.dart';

/// Whether [error] is an expected, transient condition (lost connection,
/// timeout, some native media errors) that is reported as non-fatal rather
/// than as a crash.
bool isRecoverableError(Object error) {
  if (error is SocketException) return true;
  if (error is HttpException) return true;
  if (error is TimeoutException) return true;
  // Dio wraps every transport error in DioException — treat connection
  // failures and timeouts as recoverable; leave badResponse / unknown
  // fatal so genuine server-side or parsing bugs still surface.
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return true;
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        return false;
    }
  }
  // Native camera / media / video pipeline hiccups thrown as
  // PlatformException — treat as recoverable since they don't
  // indicate a Dart bug.
  if (error is PlatformException) {
    const recoverableCodes = {'VideoError', 'network_error', 'timeout'};
    if (recoverableCodes.contains(error.code)) return true;
  }
  return false;
}

/// Safely records an error to Crashlytics from any caller — including
/// callers that fire BEFORE `Firebase.initializeApp` completes (e.g.
/// `runZonedGuarded` catching an init-time throw). Returns silently if
/// Firebase isn't ready; never re-throws.
///
/// What the user wrote stays on the phone: the error goes as its
/// [reportableError].
///
/// [fatal] defaults to `!isRecoverableError(error)`.
void reportZoneError(
  Object error,
  StackTrace stack, {
  String? reason,
  bool? fatal,
}) {
  if (Firebase.apps.isEmpty) {
    debugPrint('[crash-reporter] Firebase not ready — dropped: $error\n$stack');
    return;
  }
  try {
    FirebaseCrashlytics.instance.recordError(
      reportableError(error),
      stack,
      reason: reason,
      fatal: fatal ?? !isRecoverableError(error),
    );
  } on Object catch (e) {
    debugPrint('[crash-reporter] recordError failed: $e');
  }
}

/// Non-fatal variant of [reportZoneError] for handled errors a service
/// wants visible in the dashboard (init failures, degraded features).
void reportNonFatal(Object error, StackTrace stack, {String? reason}) {
  reportZoneError(error, stack, reason: reason, fatal: false);
}
