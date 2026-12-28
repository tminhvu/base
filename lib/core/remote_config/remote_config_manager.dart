// lib/core/remote_config/remote_config_manager.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

import '../constants/const_globals.dart';
import '../shared/utils/crash_reporter.dart';
import '../shared/utils/firebase_log.dart';
import '../shared/utils/logger_helper.dart';
import 'remote_keys.dart';

/// Firebase Remote Config wrapper — defaults → fetchAndActivate in the
/// background (one retry) → typed getters that never throw.
///
/// Called from `initializeServices()` only when `AppConfig.firebaseReady`.
class RemoteConfigManager {
  RemoteConfigManager._privateConstructor() : _injected = null;

  /// Test-only constructor — pass a mock so the boot sequence runs without
  /// Firebase.
  @visibleForTesting
  RemoteConfigManager.forTesting(FirebaseRemoteConfig remoteConfig)
    : _injected = remoteConfig;

  static final RemoteConfigManager instance =
      RemoteConfigManager._privateConstructor();

  final FirebaseRemoteConfig? _injected;

  // TODO(human): set the per-platform prefix for this app's keys (e.g.
  // `myapp_ios_` on iOS / `myapp_android_` on Android). Both flavors share it;
  // the flavor split comes from the Firebase project each flavor points at.
  static const String _iosPrefix = 'app000_';
  static const String _androidPrefix = 'app000_';

  /// Builds a platform-scoped key/collection name: `<prefix><name>`. Also
  /// usable for Firestore collection names and any free-form key outside
  /// [RemoteKeys].
  static String keyFor(String name) {
    final prefix = Platform.isAndroid ? _androidPrefix : _iosPrefix;
    return '$prefix$name';
  }

  /// `late final` instead of eager — `FirebaseRemoteConfig.instance` calls
  /// `Firebase.app()` implicitly and throws `[core/no-app]` in an isolate
  /// that hasn't initialized Firebase. `late` defers the access into the
  /// try/catch of the getters below. The initializer re-runs on the next
  /// access if the previous one threw (Dart spec).
  late final FirebaseRemoteConfig _remoteConfig =
      _injected ?? FirebaseRemoteConfig.instance;

  /// This launch's fetch, retry included. Null until [initConfig] starts it.
  Future<void>? _fetch;

  /// Completes when this launch's fetch has ended, with new values or
  /// without. Never fails, and is already complete when no fetch was started
  /// (Firebase not ready). The fetch times out after 5 s and is retried
  /// once, so a screen that must not hold the user that long adds its own
  /// `timeout`.
  Future<void> get fetched => _fetch ?? Future<void>.value();

  /// Firebase's own default: a launch inside this window reads the cached
  /// values and makes no request. Firebase throttles an app that fetches
  /// much more often.
  static const Duration productionFetchInterval = Duration(hours: 12);

  StreamSubscription<RemoteConfigUpdate>? _updates;

  /// Applies the fetch settings and the in-app defaults, then starts the
  /// fetch WITHOUT waiting for it: this runs before `runApp()`, and the first
  /// frame must not wait on the network. Until [fetched] completes, the
  /// getters serve the values activated on an earlier launch (the SDK keeps
  /// them on disk), or the defaults on a first launch. Never throws.
  ///
  /// [minimumFetchInterval] is how old the cached values may be before a
  /// launch fetches again. Pass a short one only in a development flavor. A
  /// change made in the Console still arrives at once: the manager listens
  /// for it and activates it while the app runs.
  Future<void> initConfig({
    Duration minimumFetchInterval = productionFetchInterval,
  }) async {
    try {
      await _remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(milliseconds: 5000),
          minimumFetchInterval: minimumFetchInterval,
        ),
      );
      await _remoteConfig.setDefaults(remoteDefaults());
      _listenForUpdates();
    } on Object catch (e, st) {
      // Never let RC block boot — getters fall back to their defaults.
      fbLog('rc', 'initConfig failed: $e');
      reportNonFatal(e, st, reason: 'RemoteConfigManager.initConfig failed');
      return;
    }
    _fetch = _fetchConfig();
  }

  /// Real-time Remote Config: the SDK fetches a published change by itself;
  /// activating it makes the getters give the new values.
  void _listenForUpdates() {
    _updates ??= _remoteConfig.onConfigUpdated.listen((update) async {
      try {
        await _remoteConfig.activate();
        fbLog('rc', 'live update: ${update.updatedKeys.join(', ')}');
      } on Object catch (e) {
        fbLog('rc', 'activating a live update failed: $e');
      }
    }, onError: (Object e) => fbLog('rc', 'live updates stopped: $e'));
  }

  /// Stops the live updates. The app keeps them for its whole life; a test
  /// calls this to end its listener.
  Future<void> dispose() async {
    await _updates?.cancel();
    _updates = null;
  }

  Future<void> _fetchConfig([bool refresh = false]) async {
    try {
      await _remoteConfig.fetchAndActivate();
      if (kDebugMode) {
        // Dump every value + its source: `remote` means it came from
        // Firebase; `defaults`/`static` are local fallbacks — use this to
        // confirm the build actually pulled Remote Config.
        fbLog(
          'rc',
          'status=${_remoteConfig.lastFetchStatus.name} '
              'lastFetch=${_remoteConfig.lastFetchTime}',
        );
        for (final entry in _remoteConfig.getAll().entries) {
          fbLog(
            'rc',
            '[${entry.value.source.name}] ${entry.key} = '
                '${entry.value.asString()}',
          );
        }
      }
    } on Object catch (e, st) {
      fbLog('rc', '_fetchConfig failed (refresh=$refresh): $e');
      if (kDebugMode) {
        debugPrint('$st');
      }
      if (!refresh) {
        // Awaited so [fetched] covers the retry too.
        await _fetchConfig(true);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Typed getters — add one per [RemoteKeys] entry.
  // ---------------------------------------------------------------------------

  /// [RemoteKeys.policyUrl], or [linkPrivacyPolicy] while that is blank.
  String get privacyPolicyUrl {
    final url = getString(RemoteKeys.policyUrl);
    return url.trim().isEmpty ? linkPrivacyPolicy : url;
  }

  // ---------------------------------------------------------------------------
  // Generic safe readers.
  // ---------------------------------------------------------------------------

  /// These read [key] under its platform-prefixed name. [fallback] is used
  /// only when the read itself throws (e.g. Firebase isn't up); a key with
  /// no remote value reads as its entry in `remoteDefaults()`.
  String getString(RemoteKeys key, {String fallback = ''}) =>
      _read(key, fallback, (k) => _remoteConfig.getString(k));

  bool getBool(RemoteKeys key, {bool fallback = false}) =>
      _read(key, fallback, (k) => _remoteConfig.getBool(k));

  int getInt(RemoteKeys key, {int fallback = 0}) =>
      _read(key, fallback, (k) => _remoteConfig.getInt(k));

  double getDouble(RemoteKeys key, {double fallback = 0}) =>
      _read(key, fallback, (k) => _remoteConfig.getDouble(k));

  /// Decodes a JSON-object value; `null` when blank or malformed.
  Map<String, dynamic>? getJson(RemoteKeys key) {
    final raw = getString(key);
    if (raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  T _read<T>(RemoteKeys key, T fallback, T Function(String key) reader) {
    try {
      return reader(key.platformKey);
    } on Object catch (error, st) {
      logger.e(
        '[RemoteConfig] read ${key.key} failed',
        error: error,
        stackTrace: st,
      );
      return fallback;
    }
  }
}
