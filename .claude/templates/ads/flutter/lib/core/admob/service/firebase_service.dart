// lib/core/admob/service/firebase_service.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  firebase_service.dart — Firebase init for the ads layer     ║
// ║                                                              ║
// ║  Firebase wiring (firebase_options.dart, the Firebase pods/   ║
// ║  Gradle plugins) is OUT of scope for the base ads template —  ║
// ║  run `/setup-firebase` first so `../../../firebase_options`   ║
// ║  exists. Each method can be called independently or sequenced.║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:convert';
import 'dart:io';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ads/ads_flutter.dart';
import '../../../app/di/di.dart';
import '../../../firebase_options.dart';
import '../model/ad_config.dart';
import 'remote_config.dart';

/// All Firebase initialization for the ads layer in one place.
class FirebaseService {
  FirebaseService._();

  // ─── Step 1: Firebase.initializeApp ───────────────────────────
  static Future<void> initFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('[FirebaseService] ✅ Firebase.initializeApp completed');
  }

  // ─── Step 2: RemoteConfig ─────────────────────────────────────
  static Future<void> initRemoteConfig() async {
    await RemoteConfigManager.instance.initConfig();
    debugPrint('[FirebaseService] ✅ RemoteConfig initialized');
  }

  // ─── Step 3: Load AdConfig ────────────────────────────────────
  /// Load the ad config from Remote Config; on empty/error fall back to the
  /// local JSON asset.
  ///
  /// [flavorName] — current flavor ('dev' or 'prod'); auto-detected from
  /// kDebugMode when omitted.
  static Future<AdConfig> loadAdConfig({String? flavorName}) async {
    try {
      final remoteConfig = RemoteConfigManager.instance.adConfig;
      if (remoteConfig.adUnits.isNotEmpty) {
        debugPrint(
          '[FirebaseService] ✅ AdConfig loaded from RemoteConfig '
          '(${remoteConfig.adUnits.length} ad units)',
        );

        // If any AdFloorConfig is missing an id (id == ""), backfill it
        // from the corresponding entry in the local JSON.
        AdConfig adConfig = remoteConfig;
        if (_hasMissingId(remoteConfig)) {
          debugPrint(
            '[FirebaseService] ⚠️ RemoteConfig has AdFloorConfig with empty '
            'id, merging ids from local JSON',
          );
          final localConfig = await _loadAdConfigFromJson(
            flavorName: flavorName,
          );
          adConfig = _mergeMissingIds(remoteConfig, localConfig);
        }

        _registerAdConfig(adConfig);
        return adConfig;
      }
    } on Exception catch (e) {
      debugPrint('[FirebaseService] ⚠️ RemoteConfig adConfig failed: $e');
    }

    debugPrint('[FirebaseService] ↩️ Fallback to local JSON adConfig');
    final adConfig = await _loadAdConfigFromJson(flavorName: flavorName);
    _registerAdConfig(adConfig);
    return adConfig;
  }

  static bool _hasMissingId(AdConfig config) {
    for (final unit in config.adUnits.values) {
      for (final floor in unit.adFloors) {
        if (floor.id.trim().isEmpty) return true;
      }
    }
    return false;
  }

  /// Backfill empty ids in [remote] using the same key+index from [local].
  /// Keeps remote's requestPercentage; only replaces an empty id.
  static AdConfig _mergeMissingIds(AdConfig remote, AdConfig local) {
    final mergedUnits = <String, AdUnitDetails>{};

    remote.adUnits.forEach((key, remoteUnit) {
      final localFloors = local.adUnits[key]?.adFloors ?? const [];

      final mergedFloors = <AdFloorConfig>[];
      for (var i = 0; i < remoteUnit.adFloors.length; i++) {
        final remoteFloor = remoteUnit.adFloors[i];

        if (remoteFloor.id.trim().isNotEmpty) {
          mergedFloors.add(remoteFloor);
          continue;
        }

        final fallbackId = i < localFloors.length ? localFloors[i].id : '';
        if (fallbackId.trim().isEmpty) {
          debugPrint(
            '[FirebaseService] ⚠️ No local id for "$key"[$i], keeping empty',
          );
          mergedFloors.add(remoteFloor);
        } else {
          debugPrint('[FirebaseService] 🔁 Backfilled local id for "$key"[$i]');
          mergedFloors.add(
            AdFloorConfig(
              id: fallbackId,
              requestPercentage: remoteFloor.requestPercentage,
            ),
          );
        }
      }

      mergedUnits[key] = AdUnitDetails(
        adFloors: mergedFloors,
        enable: remoteUnit.enable,
      );
    });

    return AdConfig(
      showAllAds: remote.showAllAds,
      interInterval: remote.interInterval,
      adUnits: mergedUnits,
    );
  }

  /// Load the ad config from the bundled JSON asset.
  /// Auto-detects platform (android/ios) and flavor (dev/prod).
  static Future<AdConfig> _loadAdConfigFromJson({String? flavorName}) async {
    final String flavor = flavorName ?? (kDebugMode ? 'dev' : 'prod');
    final String platformName = Platform.isAndroid ? 'android' : 'ios';
    final String jsonPath =
        'assets/ads_unit_id/$flavor/ads_id_$platformName.json';

    try {
      final String jsonString = await rootBundle.loadString(jsonPath);
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      final adConfig = AdConfig.fromJson(jsonMap);
      debugPrint(
        '[FirebaseService] ✅ AdConfig loaded from $jsonPath '
        '(${adConfig.adUnits.length} ad units)',
      );
      return adConfig;
    } on Exception catch (e) {
      debugPrint('[FirebaseService] ❌ Failed to load $jsonPath: $e');
      // Safe empty config.
      return AdConfig(showAllAds: true, interInterval: 40, adUnits: {});
    }
  }

  static void _registerAdConfig(AdConfig adConfig) {
    if (getIt.isRegistered<AdConfig>()) {
      getIt.unregister<AdConfig>();
    }
    getIt.registerSingleton<AdConfig>(adConfig);
  }

  // ─── Step: fetchAndActivate (extra defaults) ──────────────────
  static Future<void> fetchAndActivateDefaults() async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.fetchAndActivate();
      debugPrint(
        '[FirebaseService] ✅ fetchAndActivate with defaults completed',
      );
    } on Exception catch (e) {
      debugPrint('[FirebaseService] ⚠️ fetchAndActivateDefaults failed: $e');
    }
  }

  // ─── Step: Crashlytics ────────────────────────────────────────
  static Future<void> initCrashlytics() async {
    FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);

    FlutterError.onError = (errorDetails) {
      if (errorDetails.library == 'image resource service') {
        FirebaseCrashlytics.instance.recordError(
          errorDetails.exception,
          errorDetails.stack,
        );
      } else {
        FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
      }
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    debugPrint('[FirebaseService] ✅ Crashlytics initialized');
  }

  // ─── Step: Analytics ──────────────────────────────────────────
  static Future<void> initAnalytics() async {
    FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
    debugPrint('[FirebaseService] ✅ Analytics initialized');
  }
}
