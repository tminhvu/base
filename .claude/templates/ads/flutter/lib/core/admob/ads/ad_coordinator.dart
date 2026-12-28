// lib/core/admob/ads/ad_coordinator.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_coordinator.dart — Ad orchestration + Predictive Loading ║
// ║  Middle layer between AdManager and the UI.                  ║
// ║                                                              ║
// ║  NOTE: the original project mapped concrete app screens to   ║
// ║  predictive ad-load lists (pushPredictiveMap / popPredictive ║
// ║  Map keyed by a business ScreenID enum). That business data  ║
// ║  was REMOVED. Predictive loading is now driven by plain      ║
// ║  route-name Strings via [registerPushPrediction] /           ║
// ║  [registerPopPrediction] — register YOUR routes at startup.  ║
// ╚══════════════════════════════════════════════════════════════╝

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../service/internet_service.dart';
import 'ad_enums.dart';
import 'ad_manager.dart';
import 'ad_models.dart';
import 'overlay_manager.dart';

/// Config for one predictive load — enough info to call [AdManager.loadAd].
class PredictiveAdEntry {
  const PredictiveAdEntry(
    this.placement, {
    this.factoryId = 'bottomMediumNative',
    this.explicitRemoteKey,
  });
  final AdMobKeys placement;
  final String factoryId;
  final AdRemoteKeys? explicitRemoteKey;
}

/// AdCoordinator — smart ad-execution orchestration.
///
/// Combines:
/// - [AdManager]: load/show/state tracking
/// - [OverlayManager]: is the screen "clean" enough to show an ad
/// - Predictive Loading: pre-load ads based on navigation behaviour
class AdCoordinator {
  AdCoordinator(this.adManager, {OverlayManager? overlayManager})
    : _overlayManager = overlayManager ?? GetIt.I<OverlayManager>();
  final AdManager adManager;
  final OverlayManager _overlayManager;

  // ─────────────────────────────────────────────
  // 🔮 Predictive Loading Maps (route name → entries)
  // ─────────────────────────────────────────────

  /// PUSH map: "while on screen X, pre-load these ads for the future".
  /// Keyed by route NAME (String). Populate via [registerPushPrediction].
  ///
  /// EXAMPLE — register at app startup:
  ///   coordinator.registerPushPrediction(LanguageRoute.name, [
  ///     PredictiveAdEntry(AdMobKeys.nativeHome,
  ///       factoryId: SmartUIExtension.largeNativeFactoryID,
  ///       explicitRemoteKey: AdRemoteKeys.isLoadNativeHome),
  ///   ]);
  final Map<String, List<PredictiveAdEntry>> pushPredictiveMap = {};

  /// POP map: "just left screen X, pre-load ads for its parent".
  /// Keyed by route NAME (String). Populate via [registerPopPrediction].
  final Map<String, List<PredictiveAdEntry>> popPredictiveMap = {};

  /// Register the ads to pre-load while [routeName] is the current screen.
  void registerPushPrediction(
    String routeName,
    List<PredictiveAdEntry> entries,
  ) {
    pushPredictiveMap[routeName] = entries;
  }

  /// Register the ads to pre-load when popping back to [routeName].
  void registerPopPrediction(
    String routeName,
    List<PredictiveAdEntry> entries,
  ) {
    popPredictiveMap[routeName] = entries;
  }

  void _log(String msg) =>
      debugPrint('------- [AD COORDINATOR] : $msg -------');

  /// Whether internet is available.
  bool _hasInternet() {
    try {
      return GetIt.I<InternetService>().isCurrentlyConnected;
    } catch (_) {
      return true;
    }
  }

  // ─────────────────────────────────────────────
  // 🔮 Predictive Triggers (by route name)
  // ─────────────────────────────────────────────

  /// Call when PUSHing into a new screen (pass the route name).
  void triggerPushPrediction(String? currentRouteName) {
    if (currentRouteName == null) return;
    if (!_hasInternet()) {
      _log('📴 No internet → skip push prediction');
      return;
    }
    final entries = pushPredictiveMap[currentRouteName];
    if (entries != null) {
      for (var entry in entries) {
        _log(
          'PUSH PREDICT: At $currentRouteName, '
          'loading ${entry.placement.name}',
        );
        adManager.loadAd(
          entry.placement,
          factoryId: entry.factoryId,
          explicitRemoteKey: entry.explicitRemoteKey,
        );
      }
    }
  }

  /// Call when POPping back to an old screen (pass the route name).
  void triggerPopPrediction(String? backToRouteName) {
    if (backToRouteName == null) return;
    if (!_hasInternet()) {
      _log('📴 No internet → skip pop prediction');
      return;
    }
    final entries = popPredictiveMap[backToRouteName];
    if (entries != null) {
      for (var entry in entries) {
        _log(
          'POP PREDICT: Back to $backToRouteName, '
          'pre-loading ${entry.placement.name}',
        );
        adManager.loadAd(
          entry.placement,
          factoryId: entry.factoryId,
          explicitRemoteKey: entry.explicitRemoteKey,
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // 🎯 Safe Show (combined with OverlayManager)
  // ─────────────────────────────────────────────

  /// Show interstitial only if the screen is clean (no dialog/sheet/etc).
  Future<void> showInterstitialSafely({
    required BuildContext context,
    required AdMobKeys placement,
    VoidCallback? onDismissed,
    VoidCallback? onFailed,
    VoidCallback? onBlocked,
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_overlayManager.isCurrentlyClean) {
      _log('🛑 Screen not clean → blocking ad $placement');
      onBlocked?.call();
      return;
    }

    adManager.showInterstitialDirect(
      context: context,
      placement: placement,
      onDismissed: onDismissed,
      onFailed: onFailed,
      explicitRemoteKey: explicitRemoteKey,
    );
  }

  /// Smart navigation combined with an OverlayManager check.
  Future<void> smartNavigate({
    required BuildContext context,
    required AdMobKeys placement,
    required VoidCallback onNavigation,
    Duration waitLimit = const Duration(milliseconds: 1500),
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_overlayManager.isCurrentlyClean) {
      _log('🛑 Screen not clean → navigate without ad');
      onNavigation();
      return;
    }

    await adManager.smartAdNavigation(
      context: context,
      placement: placement,
      onNavigation: onNavigation,
      waitLimit: waitLimit,
      explicitRemoteKey: explicitRemoteKey,
    );
  }

  /// Smart navigation + OverlayManager check, for a Rewarded ad.
  Future<void> smartRewardedNavigate({
    required BuildContext context,
    required AdMobKeys placement,
    required VoidCallback onNavigation,
    VoidCallback? onUserEarnedReward,
    Duration waitLimit = const Duration(milliseconds: 1500),
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_overlayManager.isCurrentlyClean) {
      _log('🛑 Screen not clean → navigate without ad');
      onNavigation();
      return;
    }

    await adManager.smartRewardedAdNavigation(
      context: context,
      placement: placement,
      onNavigation: onNavigation,
      onUserEarnedReward: onUserEarnedReward,
      waitLimit: waitLimit,
      explicitRemoteKey: explicitRemoteKey,
    );
  }

  // ─────────────────────────────────────────────
  // 🎯 Safe Show Rewarded (combined with OverlayManager)
  // ─────────────────────────────────────────────

  Future<void> showRewardedSafely({
    required BuildContext context,
    required AdMobKeys placement,
    VoidCallback? onDismissed,
    VoidCallback? onFailed,
    VoidCallback? onBlocked,
    VoidCallback? onUserEarnedReward,
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_overlayManager.isCurrentlyClean) {
      _log('🛑 Screen not clean → blocking rewarded ad $placement');
      onBlocked?.call();
      return;
    }

    adManager.showRewardedDirect(
      context: context,
      placement: placement,
      onDismissed: onDismissed,
      onFailed: onFailed,
      onUserEarnedReward: onUserEarnedReward,
      explicitRemoteKey: explicitRemoteKey,
    );
  }

  // ─────────────────────────────────────────────
  // 📥 Preload helpers
  // ─────────────────────────────────────────────

  void preloadInterstitials(List<AdMobKeys> placements) {
    for (final placement in placements) {
      adManager.loadInterstitial(placement);
    }
  }

  void preloadNatives(
    List<AdMobKeys> placements, {
    String factoryId = 'bottomMediumNative',
  }) {
    for (final placement in placements) {
      adManager.loadNative(placement, factoryId: factoryId);
    }
  }

  void preloadBanners(List<AdMobKeys> placements) {
    for (final placement in placements) {
      adManager.loadBanner(placement);
    }
  }

  void preloadRewardeds(List<AdMobKeys> placements) {
    for (final placement in placements) {
      adManager.loadRewarded(placement);
    }
  }

  /// Mixed preload — auto-dispatches by placement type.
  void preloadAds(
    List<AdMobKeys> placements, {
    String factoryId = 'bottomMediumNative',
    AdRemoteKeys? explicitRemoteKey,
  }) {
    if (!_hasInternet()) {
      _log('📴 No internet → skip preload');
      return;
    }
    for (final placement in placements) {
      adManager.loadAd(
        placement,
        factoryId: factoryId,
        explicitRemoteKey:
            explicitRemoteKey ?? placement.remoteKeys.firstOrNull,
      );
    }
  }

  // ─────────────────────────────────────────────
  // 📊 Status
  // ─────────────────────────────────────────────

  AdState getState(AdMobKeys placement) => adManager.getAdState(placement);

  Stream<AdState> getStateStream(AdMobKeys placement) =>
      adManager.getAdStateStream(placement);

  bool isReady(AdMobKeys placement) => adManager.isAdReady(placement);
}
