// lib/core/admob/ads/ads_flags.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ads_flags.dart — Global ads feature flags (TEMPLATE)        ║
// ║  Self-contained replacement for the host app's "Global"      ║
// ║  singleton. Fill / wire these to your own remote-config or   ║
// ║  build flavor as needed.                                     ║
// ╚══════════════════════════════════════════════════════════════╝

/// Ads level a build can fix with `--dart-define=ADS_MODE=none|normal|full`.
enum AdsMode { none, normal, full }

/// Lightweight global flags used by the ads layer.
///
/// In the original project these lived in an app-wide `Global` singleton
/// (mixed with unrelated business state). For a reusable ads layer they are
/// isolated here so `lib/core/admob` stays self-contained.
///
/// Wire [isFullAds] to whatever you use to A/B "aggressive" vs "normal" ad
/// density (e.g. a remote-config boolean). A build that sets `ADS_MODE`
/// fixes the level instead: [isFullAds] then ignores later assignments, and
/// `none` turns every ad off ([adsEnabled] is false).
class AdsFlags {
  AdsFlags({String adsMode = const String.fromEnvironment('ADS_MODE')})
    : fixedMode = _parse(adsMode),
      _isFullAds = _parse(adsMode) == AdsMode.full;

  static final AdsFlags instance = AdsFlags();

  /// The level fixed by the build, or null when `ADS_MODE` was not given.
  final AdsMode? fixedMode;

  bool _isFullAds;

  /// False only when the build fixed `ADS_MODE=none`.
  bool get adsEnabled => fixedMode != AdsMode.none;

  /// When true, the layout/decoration getters in `ad_extensions.dart` use the
  /// "full ads" variant; otherwise the "normal" variant. Default: false.
  ///
  /// EXAMPLE — drive it from remote config at startup:
  /// `AdsFlags.instance.isFullAds = remoteConfig.getBool('is_full_ads');`
  bool get isFullAds => _isFullAds;

  /// Ignored when the build fixed the level with `ADS_MODE`.
  set isFullAds(bool value) {
    if (fixedMode == null) _isFullAds = value;
  }

  /// Empty means "not fixed". Anything else must be one of [AdsMode]: a typo
  /// in the build flag must not quietly build with remote-config ads.
  static AdsMode? _parse(String value) {
    if (value.isEmpty) return null;
    for (final mode in AdsMode.values) {
      if (mode.name == value) return mode;
    }
    throw ArgumentError.value(
      value,
      'ADS_MODE',
      'expected none, normal or full',
    );
  }
}
