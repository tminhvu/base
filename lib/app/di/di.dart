// lib/app/di/di.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/enum/env_enum.dart';
import '../../core/exceptions/error_text.dart';
import '../../core/exceptions/failure.dart';
import '../../core/exceptions/failure_logger.dart';
import '../../core/remote_config/remote_config_manager.dart';
import '../../core/shared/utils/boot_timeline.dart';
import '../../core/shared/utils/crash_reporter.dart';
import '../../data/services/fcm_service.dart';
import '../../data/services/local_notification_service.dart';
import '../../data/sources/base_api.dart';
import '../../data/sources/database/app_database.dart';
import '../../data/sources/dio_factory.dart';
import '../../data/sources/fake/fake_backend.dart';
import '../../data/sources/local_data_source.dart';
import '../../data/sources/performance_interceptor.dart';
import '../../features/sample/data/sample_fakes.dart';
import '../../features/sample/data/sample_repository_impl.dart';
import '../../features/sample/domain/sample_repository.dart';
import '../../features/sample/presentation/cubit/sample_cubit.dart';
import '../app_config.dart';
import '../navigation/app_router.dart';
import '../start_step.dart';

/// Global service locator. Resolve with `getIt<T>()`.
final getIt = GetIt.instance;

/// Register all app dependencies. Called from `AppConfig.init()`.
///
/// Order matters: register low-level deps (storage, db, router) BEFORE the
/// repositories / cubits that depend on them. Use `registerSingleton` for
/// already-constructed eager deps, `registerLazySingleton` otherwise.
///
/// Cubit lifetime rule: page-scoped cubits → `registerFactory` (a new one per
/// page). App-wide / state-must-survive cubits → `registerLazySingleton`, and
/// provide them with `BlocProvider.value(value: getIt<T>())` — NEVER
/// `BlocProvider(create: (_) => getIt<T>())`, which closes the singleton on
/// the first dispose ("Cannot emit new states after calling close").
///
/// [useFakeBackend] is the build's `FAKE_API` define; a test passes `true` to
/// run the whole graph with no network.
Future<void> configDependencies({
  required Env env,
  required String baseUrl,
  bool useFakeBackend = fakeApiRequested,
}) async {
  // ---- Env ----
  // Active flavor, resolvable anywhere via `getIt<Env>()`.
  getIt.registerSingleton<Env>(env);

  // ---- Networking ----
  // Interceptors live in DioFactory. Add endpoints to BaseApi, then rerun
  // build_runner. A second backend gets its own Dio + @RestApi class.
  // An app with a login adds `AuthInterceptor` here (see its file header).
  final dio = DioFactory.build(
    env: env,
    baseUrl: baseUrl,
    interceptors: [
      // Request times and statuses in Firebase Performance Monitoring.
      if (AppConfig.getInstance().firebaseReady)
        PerformanceInterceptor(FirebasePerformance.instance),
    ],
  );
  // The fake backend answers in place of the network: dev flavor only, built
  // with `--dart-define=FAKE_API=true`. A developer menu changes
  // `getIt<FakeBackend>().config` to make every answer slow or failing.
  final fakeBackend = env == Env.dev && useFakeBackend ? FakeBackend() : null;
  if (fakeBackend != null) {
    dio.httpClientAdapter = fakeBackend;
    getIt.registerSingleton<FakeBackend>(fakeBackend);
  }
  getIt.registerSingleton<Dio>(dio);
  getIt.registerSingleton<BaseApi>(BaseApi(dio));

  // ---- Storage ----
  // SharedPreferences → small, non-sensitive key/value data.
  final sharedPreferences = await _openPreferences();
  if (sharedPreferences != null) {
    getIt.registerSingleton<SharedPreferences>(sharedPreferences);
  }
  getIt.registerSingleton<LocalDataSource>(
    LocalDataSourceImpl(sharedPreferences),
  );

  // Secure storage → tokens, API keys, PII.
  getIt.registerSingleton<FlutterSecureStorage>(const FlutterSecureStorage());

  // Drift — opens the sqlite file on first access. Lazy so tests can
  // override with `AppDatabase.forTesting(NativeDatabase.memory())` via
  // `getIt.registerSingleton` before `configDependencies` runs.
  getIt.registerLazySingleton<AppDatabase>(AppDatabase.new);

  // ---- Firebase ----
  // Lazy: resolving touches `.instance`, which throws when Firebase failed
  // to initialize. Gate call sites on `AppConfig.getInstance().firebaseReady`.
  getIt.registerLazySingleton<FirebaseAnalytics>(
    () => FirebaseAnalytics.instance,
  );
  getIt.registerLazySingleton<FirebaseFirestore>(
    () => FirebaseFirestore.instance,
  );
  getIt.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);

  // ---- App infrastructure ----
  getIt.registerSingleton<AppRouter>(AppRouter());

  getIt.registerLazySingleton<LocalNotificationService>(
    () => LocalNotificationService.instance,
  );

  getIt.registerLazySingleton<FcmService>(
    () => FcmService(notificationService: getIt<LocalNotificationService>()),
  );

  getIt.registerLazySingleton<ConnectivityService>(ConnectivityService.new);

  // ---- Features ----
  // One block per feature. `dart run tool/new_feature.dart <name>` writes a
  // feature in the sample's shape and adds its block here.

  // ---- Sample feature ----
  // EXAMPLE — the shape of every feature: its repository (contract in
  // `domain/`, implementation in `data/`) as a lazy singleton, its
  // page-scoped cubit as a factory. Delete with the feature (see
  // `features/sample/domain/sample_repository.dart`).
  getIt.registerLazySingleton<SampleRepository>(
    () => SampleRepositoryImpl(api: getIt<BaseApi>()),
  );
  getIt.registerFactory<SampleCubit>(
    () => SampleCubit(getIt<SampleRepository>()),
  );
  if (fakeBackend != null) registerSampleFakes(fakeBackend);

  // new-feature:registrations (tool/new_feature.dart inserts above this line)
}

/// The phone's preferences store, or null when it can't be opened: a throw
/// here would leave the splash up for good. The app then starts as on a first
/// launch.
Future<SharedPreferences?> _openPreferences() async {
  try {
    return await SharedPreferences.getInstance();
  } on Object catch (error, stackTrace) {
    logFailure(
      CacheFailure(
        'Could not open the preferences store: ${errorText(error)}',
        stackTrace: stackTrace,
      ),
    );
    return null;
  }
}

/// Pre-app service initialization — runs before `runApp()`, so every step
/// must be failure-tolerant (see the RULE on [AppConfig]) and goes through
/// [startStep], which waits for none of them for good. [timeline] gets a mark
/// after each step (debug builds only).
Future<void> initializeServices({BootTimeline? timeline}) async {
  // No `onTap` wired here — the OS brings the app to foreground on tap. For
  // deep links, re-call `initialize(onTap: ...)`-style wiring from the app
  // layer or read `getLaunchPayload()` on the first screen.
  await startStep(
    'notifications',
    getIt<LocalNotificationService>().initialize(),
  );
  timeline?.mark('notifications');

  await startStep('connectivity', getIt<ConnectivityService>().init());
  timeline?.mark('connectivity');

  if (AppConfig.getInstance().firebaseReady) {
    // Local work only (settings + defaults); the fetch runs in the
    // background. A screen that needs this launch's values awaits
    // `RemoteConfigManager.instance.fetched`.
    // The dev flavor fetches at every launch, so a tester sees a Console
    // change at once; prod keeps Firebase's 12 hours.
    await startStep(
      'remoteConfig',
      RemoteConfigManager.instance.initConfig(
        minimumFetchInterval: getIt<Env>() == Env.dev
            ? Duration.zero
            : RemoteConfigManager.productionFetchInterval,
      ),
    );
    timeline?.mark('remoteConfig');

    // FCM phase 2 only (listeners + token) — AFTER local notifications
    // (Android foreground display uses the default channel). The permission
    // prompt (phase 1) is deferred to a screen with context.
    unawaited(
      getIt<FcmService>().completeInit().catchError(
        (Object e, StackTrace st) =>
            reportNonFatal(e, st, reason: 'FcmService.completeInit failed'),
      ),
    );
  }

  debugPrint('[AppConfig] Pre-app services initialized');
}

/// Post-app service initialization (needs a `BuildContext` — call once the
/// first frame is up, e.g. from the first screen).
Future<void> initializeServicesWithContext(BuildContext context) async {
  // e.g. ATT prompt, consent flow, in-app-review priming, FCM permission…
  if (!context.mounted) return;
  debugPrint('[AppConfig] Post-app services initialized');
}
