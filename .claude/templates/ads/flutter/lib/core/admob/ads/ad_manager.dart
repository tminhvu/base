// lib/core/admob/ads/ad_manager.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_manager.dart — Core ad management (RxDart)               ║
// ║  BehaviorSubject state + smart navigation. Wraps flutter_ads ║
// ║  controllers (AdFloors / ShowRate / etc.).                   ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';
import 'package:rxdart/rxdart.dart';

import '../model/ad_config.dart';
import '../service/internet_service.dart';
import '../service/remote_config.dart';
import 'ad_enums.dart';
import 'ad_lifecycle_observer.dart';
import 'ad_models.dart';
import 'ad_native_full_widgets.dart';
import 'ads_flags.dart';

class AdManager {
  AdManager({AdsFlags? flags}) : _flags = flags ?? AdsFlags.instance {
    for (var placement in AdMobKeys.values) {
      _adControllers[placement] = BehaviorSubject<AdState>.seeded(
        AdState(status: AdStatus.init),
      );
    }
  }
  // ─────────────────────────────────────────────
  // 📦 State
  // ─────────────────────────────────────────────
  final AdsFlags _flags;
  final Map<AdMobKeys, BehaviorSubject<AdState>> _adControllers = {};
  final Map<AdMobKeys, int> _clickAttempts = {};

  /// Generation counter — incremented on every smart*Navigation call.
  /// Stale callbacks (timeout/sub) check the generation and skip if stale.
  final Map<AdMobKeys, int> _navGeneration = {};

  /// Pending subscriptions from a waiting branch — cancelled on the next call.
  final Map<AdMobKeys, List<StreamSubscription>> _pendingNavSubs = {};

  /// Bump generation + cancel pending subs for [key].
  /// Returns the new generation for the callback to capture.
  int _nextNavGen(AdMobKeys key) {
    for (final s in (_pendingNavSubs[key] ?? [])) {
      s.cancel();
    }
    _pendingNavSubs.remove(key);
    _navGeneration[key] = (_navGeneration[key] ?? 0) + 1;
    return _navGeneration[key]!;
  }

  /// Whether [gen] is still the current generation for [key].
  bool _isNavGenValid(AdMobKeys key, int gen) => _navGeneration[key] == gen;

  /// Ad config (loaded from JSON / remote).
  AdConfig? _adConfig;

  /// Minimum interval between two interstitial shows (seconds).
  int get interInterval => _adConfig?.interInterval ?? 15;

  void _log(AdMobKeys p, String msg) =>
      debugPrint('[ADS LOG] [${p.name.toUpperCase()}] : $msg');

  /// Whether internet is available (via [InternetService] from GetIt).
  bool _hasInternet() {
    try {
      return GetIt.I<InternetService>().isCurrentlyConnected;
    } catch (_) {
      // InternetService not registered → allow by default.
      return true;
    }
  }

  // ─────────────────────────────────────────────
  // 🏗️ Initialize
  // ─────────────────────────────────────────────

  /// Call once in main() to set the config loaded from JSON.
  void initialize(AdConfig adConfig) {
    _adConfig = adConfig;
    debugPrint(
      '[AdManager] ✅ Initialized with ${adConfig.adUnits.length} ad units, '
      'interInterval: ${adConfig.interInterval}s',
    );
  }

  // ─────────────────────────────────────────────
  // 📡 Stream API
  // ─────────────────────────────────────────────

  /// The BehaviorSubject for one placement.
  BehaviorSubject<AdState> getController(AdMobKeys placement) {
    return _adControllers[placement]!;
  }

  /// State stream, distinct on status + adObject identity.
  ///
  /// Compares adObject too, so a fresh controller loaded while status is
  /// still `loaded` (e.g. predictive reload) is not swallowed.
  Stream<AdState> getAdStateStream(AdMobKeys placement) {
    return _adControllers[placement]!.stream.distinct(
      (prev, next) =>
          prev.status == next.status && identical(prev.adObject, next.adObject),
    );
  }

  /// Current state (synchronous).
  AdState getAdState(AdMobKeys placement) {
    return _adControllers[placement]!.value;
  }

  // ─────────────────────────────────────────────
  // 🔍 State checks
  // ─────────────────────────────────────────────

  /// Whether an ad is ready to show.
  bool isAdReady(AdMobKeys placement) {
    final state = getAdState(placement);
    return state.status == AdStatus.loaded && !state.isExpired;
  }

  /// Whether the placement is enabled (via remote-config toggle keys). Always
  /// false in a build fixed to `ADS_MODE=none`.
  bool isAdEnabled(AdMobKeys placement, {AdRemoteKeys? explicitRemoteKey}) {
    if (!_flags.adsEnabled) return false;

    if (explicitRemoteKey != null) {
      return RemoteConfigManager.instance.checkAdAvailability(
        explicitRemoteKey,
      );
    }

    if (placement.remoteKeys.isEmpty) {
      return false;
    }

    // Default to the first key if no explicit key is passed.
    return RemoteConfigManager.instance.checkAdAvailability(
      placement.remoteKeys.first,
    );
  }

  /// The list of [AdFloorConfig] for one placement.
  List<AdFloorConfig> getAdFloors(AdMobKeys placement) {
    return _adConfig?.getAds(placement.adKey) ?? [];
  }

  // ─────────────────────────────────────────────
  // ⏱️ Interstitial interval check
  // ─────────────────────────────────────────────

  bool canShowInterstitial() {
    bool checkResume() {
      if (MyAds.instance.appLifecycleReactor != null) {
        return MyAds.instance.appLifecycleReactor!.shouldShowInter;
      } else {
        return true;
      }
    }

    try {
      return MyAds.instance.checkShowInter() && checkResume();
    } catch (e) {
      debugPrint('[AdManager] ⏱️ Interval check FAILED: $e');
      return true;
    }
  }

  void _recordInterstitialShown() {
    MyAds.instance.interLastTime = DateTime.now();
  }

  // ─────────────────────────────────────────────
  // 📥 Load Ad (universal dispatcher)
  // ─────────────────────────────────────────────

  /// Load an ad, dispatching by [AdMobKeys.adType].
  void loadAd(
    AdMobKeys placement, {
    String factoryId = 'bottomMediumNative',
    AdRemoteKeys? explicitRemoteKey,
  }) {
    switch (placement.adType) {
      case AdPlacementType.interstitial:
        loadInterstitial(placement, explicitRemoteKey: explicitRemoteKey);
        break;
      case AdPlacementType.rewarded:
        loadRewarded(placement, explicitRemoteKey: explicitRemoteKey);
        break;
      case AdPlacementType.native:
        loadNative(
          placement,
          factoryId: factoryId,
          explicitRemoteKey: explicitRemoteKey,
        );
        break;
      case AdPlacementType.banner:
        loadBanner(placement, explicitRemoteKey: explicitRemoteKey);
        break;
      case AdPlacementType.appOpen:
        // App open ads are managed by flutter_ads' appLifecycleReactor;
        // wire MyAds.instance.initAppOpenAd(...) at startup if you need them.
        _log(placement, '⚠️ App open ad loading not implemented here');
        break;
    }
  }

  // ─────────────────────────────────────────────
  // 📥 Load Interstitial
  // ─────────────────────────────────────────────

  void loadInterstitial(
    AdMobKeys placement, {
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final controller = _adControllers[placement]!;

    if (!_hasInternet()) {
      _log(placement, '📴 No internet → skip load');
      return;
    }

    if (controller.value.status == AdStatus.loading ||
        (controller.value.status == AdStatus.loaded &&
            !controller.value.isExpired)) {
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Ad disabled in config');
      return;
    }

    final adFloors = getAdFloors(
      placement,
    ).where((f) => f.id.isNotEmpty).toList();
    if (adFloors.isEmpty) {
      _log(placement, '⚠️ No ad floors configured');
      return;
    }

    _log(placement, 'Starting Load...');

    // Dispose the old controller (reload after impression/clicked/expired).
    _safeDisposeOldAd(controller.value.adObject);

    controller.add(AdState(status: AdStatus.loading));

    final interController = InterstitialAdController(
      adFloors: adFloors,
      adKey: placement.adKey,
    );

    interController
      ..onLoaded = (ad) {
        _log(placement, '✅ Loaded successfully');
        controller.add(
          AdState(
            status: AdStatus.loaded,
            adObject: interController,
            lastLoadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        _log(placement, '❌ Load Failed: ${error.message}');
        controller.add(AdState(status: AdStatus.loadFailed));
      };

    interController.load();
  }

  // ─────────────────────────────────────────────
  // 📥 Load Rewarded
  // ─────────────────────────────────────────────

  void loadRewarded(AdMobKeys placement, {AdRemoteKeys? explicitRemoteKey}) {
    final controller = _adControllers[placement]!;

    if (!_hasInternet()) {
      _log(placement, '📴 No internet → skip load rewarded');
      return;
    }

    if (controller.value.status == AdStatus.loading ||
        (controller.value.status == AdStatus.loaded &&
            !controller.value.isExpired)) {
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Rewarded ad disabled in config');
      return;
    }

    final adFloors = getAdFloors(
      placement,
    ).where((f) => f.id.isNotEmpty).toList();
    if (adFloors.isEmpty) {
      _log(placement, '⚠️ No rewarded ad floors configured');
      return;
    }

    _log(placement, '🎁 Starting Rewarded Load...');

    _safeDisposeOldAd(controller.value.adObject);

    controller.add(AdState(status: AdStatus.loading));

    final rewardController = RewardedAdController(
      adFloors: adFloors,
      adKey: placement.adKey,
    );

    rewardController
      ..onLoaded = (ad) {
        _log(placement, '✅ Rewarded loaded successfully');
        controller.add(
          AdState(
            status: AdStatus.loaded,
            adObject: rewardController,
            lastLoadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        _log(placement, '❌ Rewarded Load Failed: ${error.message}');
        controller.add(AdState(status: AdStatus.loadFailed));
      };

    rewardController.load();
  }

  // ─────────────────────────────────────────────
  // 📥 Load Native
  // ─────────────────────────────────────────────

  /// [factoryId] is the registered NativeAdFactory id (Android/iOS).
  void loadNative(
    AdMobKeys placement, {
    String factoryId = 'bottomMediumNative',
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final controller = _adControllers[placement]!;

    if (!_hasInternet()) {
      _log(placement, '📴 No internet → skip load native');
      return;
    }

    if (controller.value.status == AdStatus.loading ||
        (controller.value.status == AdStatus.loaded &&
            !controller.value.isExpired)) {
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Native ad disabled in config');
      return;
    }

    final adFloors = getAdFloors(placement);
    if (adFloors.isEmpty) {
      _log(placement, '⚠️ No native ad floors configured');
      return;
    }

    _log(placement, '📰 Starting Native Load...');

    _safeDisposeOldAd(controller.value.adObject);

    controller.add(AdState(status: AdStatus.loading));

    final nativeController = NativeAdController(
      adFloors: adFloors,
      factoryId: factoryId,
      adKey: placement.adKey,
    );

    nativeController
      ..onLoaded = (ad) {
        _log(placement, '✅ Native loaded successfully');
        controller.add(
          AdState(
            status: AdStatus.loaded,
            adObject: nativeController,
            lastLoadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        _log(placement, '❌ Native Load Failed: ${error.message}');
        controller.add(AdState(status: AdStatus.loadFailed));
      }
      ..onAdClicked = (ad) {
        _log(placement, '👆 Native ad clicked');
        controller.add(
          AdState(status: AdStatus.clicked, adObject: nativeController),
        );
      }
      ..onAdImpression = (ad) {
        _log(placement, '👁️ Native ad impression');
        controller.add(
          AdState(status: AdStatus.impression, adObject: nativeController),
        );
      };

    nativeController.load();
  }

  // ─────────────────────────────────────────────
  // 📥 Load Banner
  // ─────────────────────────────────────────────

  void loadBanner(AdMobKeys placement, {AdRemoteKeys? explicitRemoteKey}) {
    final controller = _adControllers[placement]!;

    if (!_hasInternet()) {
      _log(placement, '📴 No internet → skip load banner');
      return;
    }

    if (controller.value.status == AdStatus.loading ||
        (controller.value.status == AdStatus.loaded &&
            !controller.value.isExpired)) {
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Banner ad disabled in config');
      return;
    }

    final adFloors = getAdFloors(placement);
    if (adFloors.isEmpty) {
      _log(placement, '⚠️ No banner ad floors configured');
      return;
    }

    _log(placement, '📐 Starting Banner Load...');

    _safeDisposeOldAd(controller.value.adObject);

    controller.add(AdState(status: AdStatus.loading));

    final bannerController = BannerAdController(
      adFloors: adFloors,
      adKey: placement.adKey,
    );

    bannerController
      ..onLoaded = (ad) {
        _log(placement, '✅ Banner loaded successfully');
        controller.add(
          AdState(
            status: AdStatus.loaded,
            adObject: bannerController,
            lastLoadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        _log(placement, '❌ Banner Load Failed: ${error.message}');
        controller.add(AdState(status: AdStatus.loadFailed));
      }
      ..onAdClicked = (ad) {
        _log(placement, '👆 Banner ad clicked');
        controller.add(
          AdState(status: AdStatus.clicked, adObject: bannerController),
        );
      }
      ..onAdImpression = (ad) {
        _log(placement, '👁️ Banner ad impression');
        controller.add(
          AdState(status: AdStatus.impression, adObject: bannerController),
        );
      };

    bannerController.load();
  }

  // ─────────────────────────────────────────────
  // 🎯 Helpers: get a loaded ad object
  // ─────────────────────────────────────────────

  /// The loaded [NativeAdController] for a placement, or null.
  ///
  /// Returns the controller while loaded/impression/clicked (still valid to
  /// re-display when scrolling back into a ListView).
  NativeAdController? getNativeAdController(AdMobKeys placement) {
    final state = getAdState(placement);
    final isValidForDisplay =
        state.status == AdStatus.loaded ||
        state.status == AdStatus.impression ||
        state.status == AdStatus.clicked;
    if (isValidForDisplay &&
        !state.isExpired &&
        state.adObject is NativeAdController) {
      return state.adObject as NativeAdController;
    }
    return null;
  }

  /// The loaded [BannerAdController] for a placement, or null.
  BannerAdController? getBannerAdController(AdMobKeys placement) {
    final state = getAdState(placement);
    final isValidForDisplay =
        state.status == AdStatus.loaded ||
        state.status == AdStatus.impression ||
        state.status == AdStatus.clicked;
    if (isValidForDisplay &&
        !state.isExpired &&
        state.adObject is BannerAdController) {
      return state.adObject as BannerAdController;
    }
    return null;
  }

  /// The loaded [RewardedAdController] for a placement, or null.
  RewardedAdController? getRewardedAdController(AdMobKeys placement) {
    final state = getAdState(placement);
    if (state.status == AdStatus.loaded &&
        !state.isExpired &&
        state.adObject is RewardedAdController) {
      return state.adObject as RewardedAdController;
    }
    return null;
  }

  // ─────────────────────────────────────────────
  // 🗑️ Dispose helpers
  // ─────────────────────────────────────────────

  /// Null callbacks + dispose one ad object.
  ///
  /// Null callbacks first to avoid ghost state updates if the ad network
  /// fires a callback AFTER dispose (race condition).
  void _safeDisposeOldAd(dynamic adObj) {
    if (adObj == null) return;

    if (adObj is InterstitialAdController) {
      adObj.onLoaded = null;
      adObj.onAdFailedToLoad = null;
      adObj.onShowed = null;
      adObj.onAdFailedToShow = null;
      adObj.onDismissed = null;
      adObj.onAdClicked = null;
      adObj.onAdImpression = null;
      adObj.dispose();
    } else if (adObj is RewardedAdController) {
      adObj.onLoaded = null;
      adObj.onAdFailedToLoad = null;
      adObj.onShowed = null;
      adObj.onAdFailedToShow = null;
      adObj.onDismissed = null;
      adObj.onAdClicked = null;
      adObj.onAdImpression = null;
      adObj.onUserEarnedReward = null;
      adObj.dispose();
    } else if (adObj is NativeAdController) {
      adObj.onLoaded = null;
      adObj.onAdFailedToLoad = null;
      adObj.onAdClicked = null;
      adObj.onAdImpression = null;
      adObj.dispose();
    } else if (adObj is BannerAdController) {
      adObj.onLoaded = null;
      adObj.onAdFailedToLoad = null;
      adObj.onAdClicked = null;
      adObj.onAdImpression = null;
      adObj.dispose();
    }
  }

  /// Dispose one placement's ad object and reset its state to init.
  void disposeAd(AdMobKeys placement) {
    final state = getAdState(placement);
    _safeDisposeOldAd(state.adObject);

    _adControllers[placement]!.add(AdState(status: AdStatus.init));
    _log(placement, '🗑️ Disposed and reset to init');
  }

  // ─────────────────────────────────────────────
  // 🔔 Fullscreen ad lifecycle notification
  // ─────────────────────────────────────────────

  void _notifyFullScreenAdShowing() {
    GetIt.I<AdLifecycleObserver>().onFullScreenAdShowing();
  }

  void _notifyFullScreenAdDismissed() {
    GetIt.I<AdLifecycleObserver>().onFullScreenAdDismissed();
  }

  // ─────────────────────────────────────────────
  // 🚀 Smart Ad Navigation (interstitial)
  // ─────────────────────────────────────────────

  /// Smart navigation combined with showing an interstitial.
  ///
  /// Flow:
  /// - Loaded → show now → navigate on dismiss
  /// - Loading + 1st click → wait [waitLimit] → if loaded, show
  /// - Loading + 2nd click → navigate immediately (don't block UX)
  /// - No ad → navigate immediately
  Future<void> smartAdNavigation({
    required BuildContext context,
    required AdMobKeys placement,
    required VoidCallback onNavigation,
    Duration waitLimit = const Duration(milliseconds: 900),
    bool autoNavigateOnTimeout = false,
    bool forceShow = false,
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_hasInternet()) {
      _log(placement, '📴 No internet → navigate without ad');
      onNavigation();
      return;
    }

    if (!canShowInterstitial() && !forceShow) {
      _log(placement, '⏱️ Interval check failed → navigate');
      onNavigation();
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Disabled → navigate');
      onNavigation();
      return;
    }

    final controller = _adControllers[placement]!;
    final status = controller.value.status;
    _clickAttempts.putIfAbsent(placement, () => 0);

    // Case 1: loaded → show now
    if (status == AdStatus.loaded && !controller.value.isExpired) {
      _clickAttempts[placement] = 0;
      _showActualAd(placement, onNavigation);
      return;
    }

    // Case 2: loading → wait with timeout
    if (status == AdStatus.loading) {
      if (_clickAttempts[placement]! >= 1) {
        _log(placement, 'FORCE NAV: Second click. Navigating and keeping ad.');
        _clickAttempts[placement] = 0;
        onNavigation();
        return;
      }

      _log(placement, 'WAITING: First click. Waiting $waitLimit...');
      final gen = _nextNavGen(placement);
      bool isProcessed = false;
      StreamSubscription<AdState>? sub;

      sub = controller.stream
          .where(
            (s) =>
                s.status == AdStatus.loaded || s.status == AdStatus.loadFailed,
          )
          .listen((s) {
            if (!isProcessed && _isNavGenValid(placement, gen)) {
              isProcessed = true;
              sub?.cancel();
              _clickAttempts[placement] = 0;
              if (s.status == AdStatus.loaded) {
                _showActualAd(placement, onNavigation);
              } else {
                onNavigation();
              }
            }
          });
      _pendingNavSubs[placement] = [if (sub != null) sub];

      Future.delayed(waitLimit, () {
        if (!isProcessed && _isNavGenValid(placement, gen)) {
          isProcessed = true;
          sub?.cancel();
          if (autoNavigateOnTimeout) {
            _clickAttempts[placement] = 0;
            onNavigation();
          } else {
            // Mark so the next click goes straight through.
            _clickAttempts[placement] = 1;
          }
        }
      });
      return;
    }

    // Case 3: init → create a new controller
    if (status == AdStatus.init) {
      showInterstitialDirect(
        context: context,
        placement: placement,
        forceShow: forceShow,
        explicitRemoteKey: explicitRemoteKey,
        onDismissed: onNavigation,
        onFailed: onNavigation,
      );
      return;
    }

    // Case 4: no ad → navigate now
    onNavigation();
  }

  // ─────────────────────────────────────────────
  // 🎬 Show Ad (InterstitialAdController)
  // ─────────────────────────────────────────────

  void _showActualAd(AdMobKeys placement, VoidCallback onNavigation) {
    final state = _adControllers[placement]!.value;
    final interController = state.adObject as InterstitialAdController;

    _log(placement, '🎬 Showing ad...');
    _notifyFullScreenAdShowing();

    interController
      ..onShowed = (ad) {
        _log(placement, '📺 Ad showed');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.shown, adObject: interController),
        );
      }
      ..onAdFailedToShow = (ad, error) {
        _log(placement, '❌ Show failed');
        _notifyFullScreenAdDismissed();
        interController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        onNavigation();
      }
      ..onDismissed = (ad) {
        _log(placement, '✋ Ad dismissed → navigating');
        _recordInterstitialShown();
        interController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        onNavigation();
      }
      ..onAdClicked = (ad) {
        _log(placement, '👆 Ad clicked');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.clicked, adObject: interController),
        );
      }
      ..onAdImpression = (ad) {
        _adControllers[placement]!.add(
          AdState(status: AdStatus.impression, adObject: interController),
        );
      };

    interController.show();
  }

  // ─────────────────────────────────────────────
  // 🎬 Show Rewarded Ad (RewardedAdController)
  // ─────────────────────────────────────────────

  void _showActualRewardedAd(
    AdMobKeys placement, {
    required VoidCallback onNavigation,
    VoidCallback? onUserEarnedReward,
  }) {
    final state = _adControllers[placement]!.value;
    final rewardController = state.adObject as RewardedAdController;

    _log(placement, '🎬 Showing rewarded ad...');
    _notifyFullScreenAdShowing();

    rewardController
      ..onShowed = (ad) {
        _log(placement, '📺 Rewarded ad showed');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.shown, adObject: rewardController),
        );
      }
      ..onAdFailedToShow = (ad, error) {
        _log(placement, '❌ Rewarded show failed');
        _notifyFullScreenAdDismissed();
        rewardController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        onNavigation();
      }
      ..onDismissed = (ad) {
        _log(placement, '✋ Rewarded ad dismissed → navigating');
        _recordInterstitialShown();
        rewardController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        onNavigation();
      }
      ..onAdClicked = (ad) {
        _log(placement, '👆 Rewarded ad clicked');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.clicked, adObject: rewardController),
        );
      }
      ..onAdImpression = (ad) {
        _adControllers[placement]!.add(
          AdState(status: AdStatus.impression, adObject: rewardController),
        );
      }
      ..onUserEarnedReward = (ad, reward) {
        _log(
          placement,
          '🏆 User earned reward: ${reward.amount} ${reward.type}',
        );
        onUserEarnedReward?.call();
      };

    rewardController.show();
  }

  // ─────────────────────────────────────────────
  // 🎬 Show Interstitial directly (simple wrapper)
  // ─────────────────────────────────────────────

  /// Quick interstitial via MyInterstitialAd (flutter_ads wrapper).
  /// Auto loading overlay + lifecycle handling. For simple cases.
  bool showInterstitialDirect({
    required BuildContext context,
    required AdMobKeys placement,
    VoidCallback? onDismissed,
    VoidCallback? onFailed,
    VoidCallback? onShowed,
    VoidCallback? onAdClicked,
    bool showLoading = true,
    bool forceShow = false,
    AdRemoteKeys? explicitRemoteKey,
  }) {
    if (!_hasInternet() ||
        !isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey) ||
        (!canShowInterstitial() && !forceShow)) {
      if (!_hasInternet()) {
        _log(placement, '📴 No internet → skip show inter direct');
      }
      onFailed?.call();
      return false;
    }

    final adFloors = getAdFloors(
      placement,
    ).where((f) => f.id.isNotEmpty).toList();
    if (adFloors.isEmpty) {
      onFailed?.call();
      return false;
    }

    // Workaround flutter_ads bug: MyInterstitialAd.init() sets
    // `isFullscreenAdShowing = true` but doesn't reset it in failure
    // callbacks → the next show bails out silently and fires no callback →
    // the caller gets stuck. If the flag is stuck true, fail fast so the
    // caller can navigate.
    if (MyAds.instance.isFullscreenAdShowing) {
      _log(placement, '⛔ isFullscreenAdShowing stuck true → fail fast');
      MyAds.instance.setFullscreenAdShowing(false);
      _notifyFullScreenAdDismissed();
      _adControllers[placement]!.add(AdState(status: AdStatus.loadFailed));
      onFailed?.call();
      return false;
    }

    _notifyFullScreenAdShowing();
    final interAd = MyInterstitialAd(
      context: context,
      adFloors: adFloors,
      adKey: placement.adKey,
      showLoading: showLoading,
      onShowed: () {
        _adControllers[placement]!.add(AdState(status: AdStatus.shown));
        onShowed?.call();
      },
      adDismissed: () {
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        _recordInterstitialShown();
        onDismissed?.call();
      },
      onFailed: () {
        _notifyFullScreenAdDismissed();
        // Safety: force-reset the flag so the next show isn't stuck.
        MyAds.instance.setFullscreenAdShowing(false);
        _adControllers[placement]!.add(AdState(status: AdStatus.loadFailed));
        onFailed?.call();
      },
      onAdClicked: () {
        onAdClicked?.call();
      },
    );

    interAd.init();
    return true;
  }

  // ─────────────────────────────────────────────
  // 🎬 Show Rewarded directly (simple wrapper)
  // ─────────────────────────────────────────────

  bool showRewardedDirect({
    required BuildContext context,
    required AdMobKeys placement,
    VoidCallback? onDismissed,
    VoidCallback? onFailed,
    VoidCallback? onShowed,
    VoidCallback? onUserEarnedReward,
    bool showLoading = true,
    AdRemoteKeys? explicitRemoteKey,
  }) {
    if (!_hasInternet() ||
        !isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      if (!_hasInternet()) {
        _log(placement, '📴 No internet → skip show rewarded direct');
      }
      onFailed?.call();
      return false;
    }

    final adFloors = getAdFloors(
      placement,
    ).where((f) => f.id.isNotEmpty).toList();
    if (adFloors.isEmpty) {
      onFailed?.call();
      return false;
    }

    // Workaround flutter_ads bug — see [showInterstitialDirect].
    if (MyAds.instance.isFullscreenAdShowing) {
      _log(placement, '⛔ isFullscreenAdShowing stuck true → fail fast');
      MyAds.instance.setFullscreenAdShowing(false);
      _notifyFullScreenAdDismissed();
      _adControllers[placement]!.add(AdState(status: AdStatus.loadFailed));
      onFailed?.call();
      return false;
    }

    _notifyFullScreenAdShowing();

    final rewardedAd = MyRewardedAd(
      context: context,
      adFloors: adFloors,
      adKey: placement.adKey,
      showLoading: showLoading,
      onShowed: () {
        _adControllers[placement]!.add(AdState(status: AdStatus.shown));
        onShowed?.call();
      },
      adDismissed: () {
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        _recordInterstitialShown();
        onDismissed?.call();
      },
      onFailed: () {
        _notifyFullScreenAdDismissed();
        MyAds.instance.setFullscreenAdShowing(false);
        _adControllers[placement]!.add(AdState(status: AdStatus.loadFailed));
        onFailed?.call();
      },
      onUserEarnedReward: () {
        onUserEarnedReward?.call();
      },
    );

    rewardedAd.init();
    return true;
  }

  // ─────────────────────────────────────────────
  // 🚀 Smart Rewarded Ad Navigation
  // ─────────────────────────────────────────────

  Future<void> smartRewardedAdNavigation({
    required BuildContext context,
    required AdMobKeys placement,
    required VoidCallback onNavigation,
    VoidCallback? onUserEarnedReward,
    Duration waitLimit = const Duration(milliseconds: 900),
    bool autoNavigateOnTimeout = false,
    AdRemoteKeys? explicitRemoteKey,
  }) async {
    if (!_hasInternet()) {
      _log(placement, '📴 No internet → navigate without rewarded ad');
      onNavigation();
      return;
    }

    if (!canShowInterstitial()) {
      _log(placement, '⏱️ Interval check failed → navigate');
      onNavigation();
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Disabled → navigate');
      onNavigation();
      return;
    }

    final controller = _adControllers[placement]!;
    final status = controller.value.status;
    _clickAttempts.putIfAbsent(placement, () => 0);

    if (status == AdStatus.loaded && !controller.value.isExpired) {
      _clickAttempts[placement] = 0;
      _showActualRewardedAd(
        placement,
        onNavigation: onNavigation,
        onUserEarnedReward: onUserEarnedReward,
      );
      return;
    }

    if (status == AdStatus.loading) {
      if (_clickAttempts[placement]! >= 1) {
        _log(placement, 'FORCE NAV: Second click. Navigating and keeping ad.');
        _clickAttempts[placement] = 0;
        onNavigation();
        return;
      }

      _log(placement, 'WAITING: First click. Waiting $waitLimit...');
      final gen = _nextNavGen(placement);
      bool isProcessed = false;
      StreamSubscription<AdState>? sub;

      sub = controller.stream
          .where(
            (s) =>
                s.status == AdStatus.loaded || s.status == AdStatus.loadFailed,
          )
          .listen((s) {
            if (!isProcessed && _isNavGenValid(placement, gen)) {
              isProcessed = true;
              sub?.cancel();
              _clickAttempts[placement] = 0;
              if (s.status == AdStatus.loaded) {
                _showActualRewardedAd(
                  placement,
                  onNavigation: onNavigation,
                  onUserEarnedReward: onUserEarnedReward,
                );
              } else {
                onNavigation();
              }
            }
          });
      _pendingNavSubs[placement] = [if (sub != null) sub];

      Future.delayed(waitLimit, () {
        if (!isProcessed && _isNavGenValid(placement, gen)) {
          isProcessed = true;
          sub?.cancel();
          if (autoNavigateOnTimeout) {
            _clickAttempts[placement] = 0;
            onNavigation();
          } else {
            _clickAttempts[placement] = 1;
          }
        }
      });
      return;
    }

    if (status == AdStatus.init) {
      showRewardedDirect(
        context: context,
        placement: placement,
        onUserEarnedReward: onUserEarnedReward,
      );
      onNavigation();
      return;
    }

    onNavigation();
  }

  // ─────────────────────────────────────────────
  // 🚀 Smart Native Full Ad Navigation
  // ─────────────────────────────────────────────

  /// Smart navigation combined with a full-screen native ad.
  /// Same flow as [smartAdNavigation] but uses NativeAdController and
  /// [showFullNativeAd] (no interstitial-interval check).
  Future<void> smartNativeFullAdNavigation({
    required AdMobKeys placement,
    required VoidCallback onNavigation,
    String factoryId = 'fullNative',
    Duration waitLimit = const Duration(milliseconds: 900),
    bool autoNavigateOnTimeout = false,
    AdRemoteKeys? explicitRemoteKey,
    VoidCallback? onNativeClosed,
    VoidCallback? onNativeExits,
  }) async {
    if (!_hasInternet()) {
      _log(placement, '📴 No internet → navigate without native ad');
      onNavigation();
      return;
    }

    if (!isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
      _log(placement, '🚫 Native disabled → navigate');
      onNavigation();
      return;
    }

    final controller = _adControllers[placement]!;
    final status = controller.value.status;
    _clickAttempts.putIfAbsent(placement, () => 0);

    if (status == AdStatus.loaded && !controller.value.isExpired) {
      _clickAttempts[placement] = 0;
      showFullNativeAd(
        placement: placement,
        factoryId: factoryId,
        explicitRemoteKey: explicitRemoteKey,
        onClosed: () {
          onNativeClosed?.call();
          onNavigation();
        },
        onExits: () {
          onNativeExits?.call();
          onNavigation();
        },
      );
      return;
    }

    if (status == AdStatus.loading) {
      if (_clickAttempts[placement]! >= 1) {
        _log(placement, 'FORCE NAV: Second click. Navigating and keeping ad.');
        _clickAttempts[placement] = 0;
        onNavigation();
        return;
      }

      _log(placement, 'WAITING: First click. Waiting $waitLimit...');
      final gen = _nextNavGen(placement);
      bool isProcessed = false;
      StreamSubscription<AdState>? sub;

      sub = controller.stream
          .where(
            (s) =>
                s.status == AdStatus.loaded || s.status == AdStatus.loadFailed,
          )
          .listen((s) {
            if (!isProcessed && _isNavGenValid(placement, gen)) {
              isProcessed = true;
              sub?.cancel();
              _clickAttempts[placement] = 0;
              if (s.status == AdStatus.loaded) {
                showFullNativeAd(
                  placement: placement,
                  factoryId: factoryId,
                  explicitRemoteKey: explicitRemoteKey,
                  onClosed: () {
                    onNativeClosed?.call();
                    onNavigation();
                  },
                  onExits: () {
                    onNativeExits?.call();
                    onNavigation();
                  },
                );
              } else {
                onNavigation();
              }
            }
          });
      _pendingNavSubs[placement] = [if (sub != null) sub];

      Future.delayed(waitLimit, () {
        if (!isProcessed && _isNavGenValid(placement, gen)) {
          isProcessed = true;
          sub?.cancel();
          if (autoNavigateOnTimeout) {
            _clickAttempts[placement] = 0;
            onNavigation();
          } else {
            _clickAttempts[placement] = 1;
          }
        }
      });
      return;
    }

    if (status == AdStatus.init) {
      showFullNativeAd(
        placement: placement,
        factoryId: factoryId,
        explicitRemoteKey: explicitRemoteKey,
        onClosed: () {
          onNativeClosed?.call();
          onNavigation();
        },
        onExits: () {
          onNativeExits?.call();
          onNavigation();
        },
      );
      return;
    }

    onNavigation();
  }

  // ─────────────────────────────────────────────
  // 🚀 Smart Native Check Navigation
  // ─────────────────────────────────────────────

  /// Check the state of one/many native ad controllers before navigating.
  ///
  /// - All controllers impressed/clicked → navigate now
  /// - Any loading/loaded:
  ///   - 1st click → wait [waitLimit] for all pending to resolve
  ///   - 2nd+ click → force navigate
  /// - Other states → navigate now
  Future<void> smartNativeCheckNavigation({
    required List<AdMobKeys> placements,
    required VoidCallback onNavigation,
    Duration waitLimit = const Duration(milliseconds: 900),
    bool autoNavigateOnTimeout = false,
  }) async {
    if (placements.isEmpty) {
      onNavigation();
      return;
    }

    if (!_hasInternet()) {
      _log(placements.first, '📴 No internet → navigate');
      onNavigation();
      return;
    }

    bool isDone(AdStatus status) =>
        status == AdStatus.impression || status == AdStatus.clicked;

    final allDone = placements.every(
      (p) => isDone(_adControllers[p]!.value.status),
    );
    if (allDone) {
      _log(
        placements.first,
        '✅ All ${placements.length} native ads impressed → navigate',
      );
      onNavigation();
      return;
    }

    final pendingPlacements = placements.where((p) {
      final status = _adControllers[p]!.value.status;
      return status == AdStatus.loading || status == AdStatus.loaded;
    }).toList();

    if (pendingPlacements.isNotEmpty) {
      final clickKey = placements.first;
      _clickAttempts.putIfAbsent(clickKey, () => 0);

      if (_clickAttempts[clickKey]! >= 1) {
        _log(
          clickKey,
          'FORCE NAV: Second click with '
          '${pendingPlacements.length} pending native ads',
        );
        _clickAttempts[clickKey] = 0;
        onNavigation();
        return;
      }

      _log(
        clickKey,
        'WAITING: ${pendingPlacements.length} pending native ads. '
        'Waiting $waitLimit...',
      );
      final gen = _nextNavGen(clickKey);

      bool isProcessed = false;
      final subs = <StreamSubscription<AdState>>[];
      int resolvedCount = 0;
      final totalPending = pendingPlacements.length;

      void tryResolve() {
        resolvedCount++;
        if (resolvedCount >= totalPending &&
            !isProcessed &&
            _isNavGenValid(clickKey, gen)) {
          isProcessed = true;
          for (final s in subs) {
            s.cancel();
          }
          _clickAttempts[clickKey] = 0;
          _log(
            clickKey,
            '✅ All $totalPending pending native ads resolved → navigate',
          );
          onNavigation();
        }
      }

      for (final p in pendingPlacements) {
        final sub = _adControllers[p]!.stream
            .where(
              (s) =>
                  s.status == AdStatus.impression ||
                  s.status == AdStatus.clicked ||
                  s.status == AdStatus.loadFailed,
            )
            .take(1)
            .listen((_) => tryResolve());
        subs.add(sub);
      }
      _pendingNavSubs[clickKey] = subs;

      Future.delayed(waitLimit, () {
        if (!isProcessed && _isNavGenValid(clickKey, gen)) {
          isProcessed = true;
          for (final s in subs) {
            s.cancel();
          }
          if (autoNavigateOnTimeout) {
            _clickAttempts[clickKey] = 0;
            _log(clickKey, '⏱️ Timeout → navigate');
            onNavigation();
          } else {
            _clickAttempts[clickKey] = 1;
          }
        }
      });
      return;
    }

    _log(placements.first, '🔄 No pending native ads → navigate');
    onNavigation();
  }

  // ─────────────────────────────────────────────
  // 🚀 Smart Inter + Native Full Navigation
  // ─────────────────────────────────────────────

  /// Show an interstitial, then a full native ad, then navigate.
  ///
  /// If the inter fails/disabled/missing → navigate straight through
  /// (do NOT show the native full). Only show the native full when the
  /// inter showed successfully and was then dismissed.
  Future<void> smartInterWithNativeFullNavigation({
    required BuildContext context,
    required AdMobKeys interPlacement,
    required AdMobKeys nativeFullPlacement,
    required VoidCallback onNavigation,
    String nativeFullFactoryId = 'fullNative',
    Duration waitLimit = const Duration(milliseconds: 900),
    bool autoNavigateOnTimeout = false,
    bool forceShow = false,
    VoidCallback? onInterShowed,
    VoidCallback? onInterClicked,
    VoidCallback? onInterDismissed,
    VoidCallback? onNativeFullClosed,
    VoidCallback? onNativeFullExits,
  }) async {
    void showNativeFullThenNavigate() {
      onInterDismissed?.call();
      showFullNativeAd(
        placement: nativeFullPlacement,
        factoryId: nativeFullFactoryId,
        onClosed: () {
          onNativeFullClosed?.call();
          onNavigation();
        },
        onExits: () {
          onNativeFullExits?.call();
          onNavigation();
        },
      );
    }

    if (!_hasInternet()) {
      _log(interPlacement, '📴 No internet → navigate without inter+native');
      onNavigation();
      return;
    }

    if (!canShowInterstitial() && !forceShow) {
      _log(interPlacement, '⏱️ Interval check failed → navigate');
      onNavigation();
      return;
    }

    if (!isAdEnabled(interPlacement)) {
      _log(interPlacement, '🚫 Inter disabled → navigate');
      onNavigation();
      return;
    }

    final controller = _adControllers[interPlacement]!;
    final status = controller.value.status;
    _clickAttempts.putIfAbsent(interPlacement, () => 0);

    if (status == AdStatus.loaded && !controller.value.isExpired) {
      _clickAttempts[interPlacement] = 0;
      _showActualAdWithNativeFull(
        interPlacement,
        showNativeFullThenNavigate: showNativeFullThenNavigate,
        onNavigation: onNavigation,
        onInterShowed: onInterShowed,
        onInterClicked: onInterClicked,
      );
      return;
    }

    if (status == AdStatus.loading) {
      if (_clickAttempts[interPlacement]! >= 1) {
        _log(interPlacement, 'FORCE NAV: Second click → navigate');
        _clickAttempts[interPlacement] = 0;
        onNavigation();
        return;
      }

      _log(interPlacement, 'WAITING: First click. Waiting $waitLimit...');
      final gen = _nextNavGen(interPlacement);
      bool isProcessed = false;
      StreamSubscription<AdState>? sub;

      sub = controller.stream
          .where(
            (s) =>
                s.status == AdStatus.loaded || s.status == AdStatus.loadFailed,
          )
          .listen((s) {
            if (!isProcessed && _isNavGenValid(interPlacement, gen)) {
              isProcessed = true;
              sub?.cancel();
              _clickAttempts[interPlacement] = 0;
              if (s.status == AdStatus.loaded) {
                _showActualAdWithNativeFull(
                  interPlacement,
                  showNativeFullThenNavigate: showNativeFullThenNavigate,
                  onNavigation: onNavigation,
                  onInterShowed: onInterShowed,
                  onInterClicked: onInterClicked,
                );
              } else {
                onNavigation();
              }
            }
          });
      _pendingNavSubs[interPlacement] = [if (sub != null) sub];

      Future.delayed(waitLimit, () {
        if (!isProcessed && _isNavGenValid(interPlacement, gen)) {
          isProcessed = true;
          sub?.cancel();
          if (autoNavigateOnTimeout) {
            _clickAttempts[interPlacement] = 0;
            onNavigation();
          } else {
            _clickAttempts[interPlacement] = 1;
          }
        }
      });
      return;
    }

    if (status == AdStatus.init) {
      showInterstitialDirect(
        context: context,
        placement: interPlacement,
        onShowed: onInterShowed,
        forceShow: forceShow,
        onAdClicked: onInterClicked,
        onDismissed: () => showNativeFullThenNavigate(),
        onFailed: () => onNavigation(),
      );
      return;
    }

    onNavigation();
  }

  // ─────────────────────────────────────────────
  // 🎬 Show Inter → then Native Full
  // ─────────────────────────────────────────────

  void _showActualAdWithNativeFull(
    AdMobKeys placement, {
    required VoidCallback showNativeFullThenNavigate,
    required VoidCallback onNavigation,
    VoidCallback? onInterShowed,
    VoidCallback? onInterClicked,
  }) {
    final state = _adControllers[placement]!.value;
    final interController = state.adObject as InterstitialAdController;

    _log(placement, '🎬 Showing inter (→ then native full)...');

    interController
      ..onShowed = (ad) {
        _log(placement, '📺 Inter showed');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.shown, adObject: interController),
        );
        onInterShowed?.call();
      }
      ..onAdFailedToShow = (ad, error) {
        _log(placement, '❌ Inter show failed → navigate');
        interController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        onNavigation(); // show failed → navigate, do NOT show native full
      }
      ..onDismissed = (ad) {
        _log(placement, '✋ Inter dismissed → show native full');
        _recordInterstitialShown();
        interController.dispose();
        _adControllers[placement]!.add(AdState(status: AdStatus.init));
        showNativeFullThenNavigate();
      }
      ..onAdClicked = (ad) {
        _log(placement, '👆 Inter clicked');
        _adControllers[placement]!.add(
          AdState(status: AdStatus.clicked, adObject: interController),
        );
        onInterClicked?.call();
      }
      ..onAdImpression = (ad) {
        _adControllers[placement]!.add(
          AdState(status: AdStatus.impression, adObject: interController),
        );
      };

    interController.show();
  }

  // ─────────────────────────────────────────────
  // 🧹 Dispose All
  // ─────────────────────────────────────────────

  void dispose() {
    for (final entry in _adControllers.entries) {
      _safeDisposeOldAd(entry.value.value.adObject);
      entry.value.close();
    }
    _adControllers.clear();
  }
}
