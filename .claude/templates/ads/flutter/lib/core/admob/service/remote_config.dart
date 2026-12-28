// lib/core/admob/service/remote_config.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  remote_config.dart — Firebase Remote Config wrapper (ads)   ║
// ║                                                              ║
// ║  NOTE: the original exposed app-specific getters (policy URL, ║
// ║  terms URL, notification toggle, ...) and a hardcoded remote  ║
// ║  key for the ad-config JSON. Those were removed. Only the     ║
// ║  generic ads remote-config logic remains. Replace the        ║
// ║  {{AD_CONFIG_REMOTE_KEY}} placeholder with your own key.     ║
// ║                                                              ║
// ║  Firebase wiring is OUT of scope for the base ads template — ║
// ║  run `/setup-firebase` first.                                ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

import '../../../app/di/di.dart';
import '../ads/ad_enums.dart';
import '../ads/ad_extensions.dart';
import '../ads/ads_flags.dart';
import '../model/ad_config.dart';
import 'ads_service.dart';

class RemoteConfigManager {
  RemoteConfigManager._privateConstructor();

  static final RemoteConfigManager instance =
      RemoteConfigManager._privateConstructor();
  final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

  /// Kill-switch for ads in this build (e.g. flip via store config).
  bool isEnableAdsInThisVersion = true;
  bool enableAllAds = true;

  /// Remote Config key holding the ad-config JSON string.
  ///
  /// EXAMPLE: 'ad_config' — set this to the key you create in the
  /// Firebase console.
  static const String adConfigRemoteKey = '{{AD_CONFIG_REMOTE_KEY}}';

  Future<void> initConfig() async {
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(milliseconds: 5000),
        minimumFetchInterval: const Duration(milliseconds: 500),
      ),
    );
    await _fetchConfig();
    _checkAllAdAvailability();
  }

  Future<void> _fetchConfig([bool refresh = false]) async {
    try {
      await _remoteConfig.setDefaults(
        AdsFlags.instance.isFullAds ? setDefaultFullAds : setDefaultNormalAds,
      );
      await _remoteConfig.fetchAndActivate();
    } catch (_) {
      if (!refresh) {
        _fetchConfig(true);
      }
    }
  }

  /// Parsed [AdConfig] from Remote Config, falling back to the locally
  /// loaded JSON (registered in di.dart) on any error / empty value.
  AdConfig get adConfig {
    try {
      final String remoteValue = _remoteConfig.getString(adConfigRemoteKey);
      if (remoteValue.isNotEmpty) {
        final Map<String, dynamic> jsonMap = json.decode(remoteValue);
        return AdConfig.fromJson(jsonMap);
      }
    } on Exception catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to parse remote $adConfigRemoteKey: $e');
      }
    }
    return getIt<AdConfig>();
  }

  void _checkAllAdAvailability() {
    enableAllAds =
        isEnableAdsInThisVersion &&
        _remoteConfig.getBool(AdRemoteKeys.isOpenAppAds.platformKey);
  }

  /// Whether a given placement toggle is enabled.
  ///
  /// Blacklist maps (forced overrides) win over the live remote value.
  bool checkAdAvailability(AdRemoteKeys key) {
    if (!AdsService.isAdmobConsent) return false;

    return AdsFlags.instance.isFullAds
        ? _handleFullAds(key)
        : _handleNormalAds(key);
  }

  bool _handleFullAds(AdRemoteKeys key) {
    return setDefaultBlackListFullAds[key.platformKey] ??
        _remoteConfig.getBool(key.platformKey);
  }

  bool _handleNormalAds(AdRemoteKeys key) {
    return setDefaultBlackListNormalAds[key.platformKey] ??
        _remoteConfig.getBool(key.platformKey);
  }

  /// Interstitial interval (seconds) from remote config.
  int get getTimeInterval {
    try {
      return _remoteConfig.getInt(AdRemoteKeys.intervalShowInter.platformKey);
    } on Exception {
      return 40;
    }
  }
}
