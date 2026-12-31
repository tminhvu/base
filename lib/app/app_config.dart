// lib/app/app_config.dart
import 'dart:async';
import 'dart:isolate';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/enum/env_enum.dart';
import '../core/exceptions/error_text.dart';
import '../core/shared/utils/boot_timeline.dart';
import '../core/shared/utils/crash_reporter.dart';
import '../core/shared/utils/firebase_log.dart';
import 'di/di.dart';
import 'observer/bloc_observer.dart';

/// App-wide bootstrap. Called from `main_dev.dart` / `main_prod.dart`
/// before `runApp()`. Single source of truth for boot order:
///
///   global error handlers (unconditional)
///   → Firebase.initializeApp (default init) → Crashlytics wiring
///   → DI (configDependencies + allReady)
///   → pre-app services (initializeServices)
///   → system chrome + Bloc.observer
///
/// Firebase uses "default init": no explicit [FirebaseOptions]. Each
/// flavor routes to the right Firebase project through the native
/// config files baked into the build:
///   - Android: `android/app/src/<flavor>/google-services.json`
///   - iOS: `ios/config/<flavor>/GoogleService-Info.plist` (copied into
///     the app bundle by ios/scripts/copy-google-service.sh)
///
/// RULE: anything awaited here runs BEFORE `runApp()` — a throw means the
/// first frame never renders and the native splash hangs forever with no
/// visible error. Every non-essential service must catch its own errors.
///
/// Pass `enableFirebase: false` for tests or early bring-up where you
/// don't want Firebase to init.
class AppConfig {
  AppConfig._();

  factory AppConfig.getInstance() => _instance;

  static final AppConfig _instance = AppConfig._();

  /// True once `Firebase.initializeApp` has succeeded. Anything touching a
  /// Firebase `.instance` during boot must gate on this.
  bool get firebaseReady => _firebaseReady;
  bool _firebaseReady = false;

  /// Boot sequence, awaited before `runApp()`: global error handlers,
  /// Firebase (unless [enableFirebase] is false), DI, startup services, then
  /// system UI mode and orientation. Every step must handle its own errors —
  /// a throw here leaves the native splash up with nothing on screen.
  Future<void> init(Env env, {bool enableFirebase = true}) async {
    // Install global error handlers FIRST and unconditionally — they check
    // [_firebaseReady] at call time, so they route to Crashlytics once it's
    // up and fall back to local logging if Firebase never initializes.
    _installGlobalErrorHandlers();

    // Debug-only timing of each step below (`[boot] …` in the console).
    final timeline = BootTimeline();

    if (enableFirebase) {
      await _initFirebase(env);
      timeline.mark('firebase');
    }

    await configDependencies(env: env, baseUrl: _baseUrl(env));
    await getIt.allReady();
    timeline.mark('di');
    await initializeServices(timeline: timeline);

    // Fullscreen chrome: status bar + nav bar hidden. Sticky immersive — an
    // edge swipe reveals the bars translucently and they auto-hide again.
    // Locked to portrait.
    //
    // To go back to normal chrome (bars always visible), swap the line below
    // for `SystemUiMode.manual, overlays: SystemUiOverlay.values` (or
    // `edgeToEdge`) AND remove ImmersiveModeObserver and
    // `withoutHiddenNavigationBar` from `lib/app.dart`.
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    // `BlocLogStyle.full` prints every field of both states instead.
    Bloc.observer = AppBlocObserver(style: BlocLogStyle.summary);
    timeline.report();
  }

  /// Initialise Firebase with a guard. On failure: log, best-effort record,
  /// leave `_firebaseReady=false` so downstream services skip Firebase and
  /// the app keeps booting.
  Future<void> _initFirebase(Env env) async {
    try {
      await Firebase.initializeApp();
      final opts = Firebase.app().options;
      fbLog(
        'init',
        'OK | flavor=${env.name} projectId=${opts.projectId} '
            'appId=${opts.appId}',
      );
      _firebaseReady = true;
      _wireCrashlytics(env);
      _wireAppCheck();
      _wirePerformance();
    } on Object catch (e, stack) {
      fbLog('init', 'FAILED | flavor=${env.name}: $e');
      reportZoneError(e, stack, reason: 'Firebase.initializeApp failed');
    }
  }

  /// App Check proves to Firebase that a request comes from this app, so a
  /// copied API key alone cannot read Firestore or call Auth. Not awaited:
  /// the token is fetched in the background, and Firebase sends it with
  /// each request once it has one.
  ///
  /// A debug build uses the debug provider: it prints a token in the device
  /// log, to register in Firebase Console → App Check → Manage debug tokens.
  /// A release build uses Play Integrity (Android) and App Attest with
  /// DeviceCheck as fallback (iOS).
  // TODO(human): register both apps in Firebase Console → App Check, then
  // turn enforcement on for Firestore and Auth. iOS: add the App Attest
  // capability in Xcode. Until then Firebase accepts requests without a
  // valid token.
  void _wireAppCheck() {
    unawaited(
      FirebaseAppCheck.instance
          .activate(
            providerAndroid: kDebugMode
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
            providerApple: kDebugMode
                ? const AppleDebugProvider()
                : const AppleAppAttestWithDeviceCheckFallbackProvider(),
          )
          .catchError(
            (Object e, StackTrace st) =>
                reportNonFatal(e, st, reason: 'App Check activate failed'),
          ),
    );
  }

  /// Performance Monitoring records the app start time by itself; Dio
  /// requests are recorded by `PerformanceInterceptor`. Off in debug, so
  /// development runs do not skew the numbers.
  void _wirePerformance() {
    unawaited(
      FirebasePerformance.instance
          .setPerformanceCollectionEnabled(!kDebugMode)
          .catchError(
            (Object e, StackTrace st) => reportNonFatal(
              e,
              st,
              reason: 'Performance collection flag failed',
            ),
          ),
    );
  }

  /// Runs only after `Firebase.initializeApp` succeeds. Collection is
  /// disabled in debug so hot-reload stack traces stay local.
  void _wireCrashlytics(Env env) {
    final crashlytics = FirebaseCrashlytics.instance;
    unawaited(crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode));

    // Only `flavor` is not auto-captured by the native SDK. App version,
    // build number, platform, OS, device model and bundle id are set by
    // Crashlytics itself — don't duplicate.
    unawaited(crashlytics.setCustomKey('flavor', env.name));

    // Errors that never reach a Flutter handler (thrown outside every zone
    // of the main isolate). The listener gets `[error, stack]`, both as
    // text.
    Isolate.current.addErrorListener(
      RawReceivePort((Object? pair) {
        if (pair is! List || pair.length != 2) return;
        final stack = pair.last;
        reportZoneError(
          errorTextOf('${pair.first ?? 'Unknown isolate error'}'),
          stack is String ? StackTrace.fromString(stack) : StackTrace.empty,
          reason: 'isolate error listener',
        );
      }).sendPort,
    );
  }

  /// Installs `FlutterError.onError` + `PlatformDispatcher.instance.onError`
  /// unconditionally. Each handler branches on [_firebaseReady] at call time.
  void _installGlobalErrorHandlers() {
    FlutterError.onError = (FlutterErrorDetails details) {
      if (_firebaseReady) {
        final crashlytics = FirebaseCrashlytics.instance;
        final reported = details.copyWith(
          exception: reportableError(details.exception),
        );
        if (isRecoverableError(details.exception)) {
          crashlytics.recordFlutterError(reported);
        } else {
          crashlytics.recordFlutterFatalError(reported);
        }
      } else {
        FlutterError.presentError(details);
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (_firebaseReady) {
        FirebaseCrashlytics.instance.recordError(
          reportableError(error),
          stack,
          fatal: !isRecoverableError(error),
        );
      } else {
        debugPrint('[app] uncaught error (Firebase not ready): $error\n$stack');
      }
      return true;
    };
  }

  // TODO(human): real API base URLs per flavor.
  static String _baseUrl(Env env) {
    switch (env) {
      case Env.dev:
        return 'https://api-dev.example.com';
      case Env.prod:
        return 'https://api.example.com';
    }
  }
}
