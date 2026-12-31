// lib/core/exceptions/failure_logger.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import '../shared/utils/logger_helper.dart';
import 'error_text.dart';
import 'failure.dart';

/// Logs a [Failure] via the app [logger] and reports it to Crashlytics as a
/// non-fatal, so handled domain failures still surface in the dashboard.
///
/// Lives apart from `failure.dart` because that file is imported by the pure
/// Dart domain layer, which must not depend on a Flutter plugin.
///
/// Skips reporting for [CancelledFailure] (intentional) and
/// [NetworkFailure] (transient, would flood the dashboard). The Crashlytics
/// call is guarded on [Firebase.apps] so unit tests and a failed Firebase
/// boot don't turn a visibility call into a new crash.
void logFailure(Failure failure) {
  if (failure is CancelledFailure) return;
  logger.e(
    '[Failure] $failure',
    error: failure,
    stackTrace: failure.stackTrace,
  );
  if (failure is NetworkFailure) return;
  if (Firebase.apps.isNotEmpty) {
    FirebaseCrashlytics.instance.recordError(
      failure,
      failure.stackTrace,
      reason: failure.message,
    );
  }
}

/// Reports an otherwise-unhandled error from a BACKGROUND ISOLATE (FCM
/// background handler, WorkManager, …).
///
/// `FlutterError.onError`, `PlatformDispatcher.onError` and the
/// `runZonedGuarded` in `main_*.dart` are per-isolate — none of them reach an
/// isolate the OS spawns. Each background entry point should install its own
/// try/catch and funnel into here. Reported NON-FATAL: these don't kill the
/// process, and filing them as crashes would fake a crash-free-users dip.
///
/// Prints as well: the realistic first failure in such an isolate is
/// `Firebase.initializeApp` itself, where a print is the only channel left.
void reportBackgroundIsolateError(
  String where,
  Object error,
  StackTrace stackTrace,
) {
  // ignore: avoid_print
  print('[background isolate: $where] $error\n$stackTrace');
  logFailure(
    UnknownFailure(
      'background isolate ($where): ${errorText(error)}',
      stackTrace: stackTrace,
    ),
  );
}
