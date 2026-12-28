// lib/core/admob/ads/ad_enums.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_enums.dart — Enums for the ads system (TEMPLATE)         ║
// ║  Re-exports AdStatus from flutter_ads + reusable enums.      ║
// ║                                                              ║
// ║  ⚠️  This file is a TEMPLATE. The big enums below (AdMobKeys, ║
// ║  AdRemoteKeys) and the default-config maps were stripped of  ║
// ║  the original app's business placements. Each structure      ║
// ║  keeps exactly ONE worked example — replace / extend with    ║
// ║  YOUR OWN placements and remote keys.                        ║
// ╚══════════════════════════════════════════════════════════════╝

import 'ad_extensions.dart';

// Re-export AdStatus from flutter_ads (avoid duplicating the enum name).
export 'package:flutter_ads/ads_flutter.dart' show AdStatus, AdStatusExtension;

/// Unified placement enum — each value is exactly one ad placement/key.
///
/// Each value carries:
/// - [adKey]    : the String key used in the JSON ad config
///                (must match a key in `assets/ads_unit_id/<flavor>/...json`)
/// - [adType]   : the ad type, known at compile time (no runtime parsing)
/// - [remoteKeys]: optional remote-config toggle keys for this placement
///
/// ── HOW TO USE ──────────────────────────────────────────────────────────
/// Add one enum value per ad slot in YOUR app. Below is ONE example per ad
/// type so the template compiles and documents the shape. Replace them.
///
/// EXAMPLE — a fuller real-world set might look like:
///   homeBanner('home_banner', AdPlacementType.banner, [AdRemoteKeys.isLoadHomeBanner]),
///   listNative('list_native', AdPlacementType.native, [AdRemoteKeys.isLoadListNative]),
///   exitInterstitial('exit_inter', AdPlacementType.interstitial, [...]),
enum AdMobKeys {
  // ── EXAMPLE: App Open ──
  openResume('open_resume', AdPlacementType.appOpen, [
    AdRemoteKeys.isOpenAppAds,
  ]),

  // ── EXAMPLE: Interstitial ──
  interSplash('inter_splash', AdPlacementType.interstitial, [
    AdRemoteKeys.isLoadInterSplash,
  ]),

  // ── EXAMPLE: Native ──
  nativeHome('native_home', AdPlacementType.native, [
    AdRemoteKeys.isLoadNativeHome,
  ]),

  // ── EXAMPLE: Banner ──
  bannerAll('banner_all', AdPlacementType.banner, [
    AdRemoteKeys.isLoadBannerAll,
  ]),

  // ── EXAMPLE: Rewarded ──
  rewardedExample('rewarded_example', AdPlacementType.rewarded, [
    AdRemoteKeys.isLoadRewardedExample,
  ]);

  // TODO(template): add the rest of your real placements above.

  const AdMobKeys(this.adKey, this.adType, this.remoteKeys);

  /// Ad key in the JSON config (e.g. 'inter_splash').
  final String adKey;

  /// Ad type — resolved at compile time, no runtime parsing required.
  final AdPlacementType adType;

  /// Remote-config toggle keys for this placement.
  final List<AdRemoteKeys> remoteKeys;

  // ── Convenience getters ──
  bool get isInterstitial => adType == AdPlacementType.interstitial;
  bool get isRewarded => adType == AdPlacementType.rewarded;
  bool get isNative => adType == AdPlacementType.native;
  bool get isBanner => adType == AdPlacementType.banner;
  bool get isAppOpen => adType == AdPlacementType.appOpen;
}

/// Remote-config keys that toggle individual ad placements on/off.
///
/// Keep names generic. ONE example per "kind" is kept below — add one entry
/// per placement you want to gate behind remote config.
///
/// EXAMPLE — original apps typically have one boolean per placement, e.g.
///   isLoadExitNative, isLoadSettingsNative, isLoadAddItemInterstitial, ...
enum AdRemoteKeys {
  // ── EXAMPLE: master switch for app-open / all ads ──
  isOpenAppAds,

  // ── EXAMPLE: per-placement toggles ──
  isLoadInterSplash,
  isLoadNativeHome,
  isLoadBannerAll,
  isLoadRewardedExample,

  // ── EXAMPLE: a numeric remote value (interval, in seconds) ──
  intervalShowInter,
  // TODO(template): add the rest of your real remote keys above.
}

/// Type of overlay currently shown on screen.
///
/// Used by [OverlayManager] to decide if the screen is "clean" enough to
/// show ads (so users don't accidentally tap an ad behind a dialog, etc.).
enum OverlayType {
  dialog,
  snackBar,
  bottomSheet,
  systemPermission,
  noInternet,
  fab,
  share,
  keyboard,
  dropdown,
}

/// Ad placement type — used to classify a placement.
enum AdPlacementType { interstitial, rewarded, native, banner, appOpen }

/// Where the install/CTA button sits on a native ad layout.
enum AdButtonPosition { top, bottom }

/// IDs passed as `factoryId` (String) to the native ad controller.
///
/// These MUST match the native factory IDs you register on the
/// Android/iOS side (see the `android/` and `ios/` ads templates).
/// Replace/extend with the factories your app actually registers.
enum AdFactory {
  // ── EXAMPLE native factory ids ──
  bottomMediumNative,
  topMediumNative,
  bottomLargeNative,
  topLargeNative,
  smallNative,
  fullNative,
  // TODO(template): match these to your registered native factories.
}

// ─────────────────────────────────────────────────────────────────────────
// 📋 Remote-config DEFAULT maps (TEMPLATE)
//
// The original project shipped 4 large maps of default remote-config values
// keyed by business placement (full vs normal density + two "blacklist"
// overrides). All business entries were removed. Each map below keeps ONE
// example entry showing the shape: `RemoteKey.platformKey -> defaultValue`.
//
// Wire these into RemoteConfig.setDefaults(...) (see service/remote_config).
// ─────────────────────────────────────────────────────────────────────────

/// Defaults used when running the "full ads" (aggressive) variant.
///
/// EXAMPLE — one boolean toggle + one numeric interval. Add one line per
/// remote key your app uses.
Map<String, dynamic> setDefaultFullAds = {
  AdRemoteKeys.isOpenAppAds.platformKey: true,
  AdRemoteKeys.isLoadNativeHome.platformKey: true,
  AdRemoteKeys.intervalShowInter.platformKey: 15,
  // TODO(template): add the rest of your "full ads" defaults here.
};

/// Defaults used when running the "normal ads" variant.
///
/// EXAMPLE — typically the same keys as [setDefaultFullAds] but with a more
/// conservative set of placements enabled.
Map<String, dynamic> setDefaultNormalAds = {
  AdRemoteKeys.isOpenAppAds.platformKey: true,
  AdRemoteKeys.isLoadNativeHome.platformKey: false,
  AdRemoteKeys.intervalShowInter.platformKey: 15,
  // TODO(template): add the rest of your "normal ads" defaults here.
};

/// Hard overrides applied on top of the "full ads" set (always wins).
///
/// EXAMPLE — force a noisy placement off regardless of remote config.
Map<String, dynamic> setDefaultBlackListFullAds = {
  AdRemoteKeys.isLoadNativeHome.platformKey: false,
  // TODO(template): add forced-off placements for the full variant here.
};

/// Hard overrides applied on top of the "normal ads" set (always wins).
///
/// EXAMPLE — force a placement off in the normal variant.
Map<String, dynamic> setDefaultBlackListNormalAds = {
  AdRemoteKeys.isLoadNativeHome.platformKey: false,
  // TODO(template): add forced-off placements for the normal variant here.
};
