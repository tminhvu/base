// lib/core/admob/ads/ad_extensions.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_extensions.dart — Extensions for "smart" ad UI           ║
// ║  Auto-tracks overlays (dialog/snackbar/sheet/dropdown) so    ║
// ║  ads hide while an overlay is visible.                       ║
// ╚══════════════════════════════════════════════════════════════╝

// import 'dart:io'; // uncomment if platformKey needs Platform.isAndroid

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../utils/logger_screen_event.dart';
import 'ad_enums.dart';
import 'ads_flags.dart';
import 'overlay_manager.dart';

/// Extension that lets UI auto-track an overlay when showing a
/// Dialog / SnackBar / BottomSheet / Dropdown (so ads are hidden).
extension SmartUIExtension on BuildContext {
  OverlayManager get _overlayManager => GetIt.I<OverlayManager>();

  /// Callback for `DropdownButton2.onMenuStateChange`.
  /// Adds an overlay while the dropdown is open, removes it on close.
  void Function(bool isOpen) onDropdownStateChange({String? name}) {
    return (bool isOpen) {
      if (isOpen) {
        _overlayManager.addOverlay(OverlayType.dropdown, name: name);
      } else {
        _overlayManager.removeOverlay(OverlayType.dropdown);
      }
    };
  }

  /// Show a dialog + auto-track the overlay (hide ads, avoid mis-taps).
  Future<T?> showSmartDialog<T>({
    required WidgetBuilder builder,
    String? name,
    Color? barrierColor,
    bool barrierDismissible = true,
  }) async {
    _overlayManager.addOverlay(OverlayType.dialog, name: name);
    LoggerScreenEvent.instance.sendLog(name ?? '');
    final result = await showDialog<T>(
      context: this,
      builder: builder,
      barrierColor: barrierColor,
      barrierDismissible: barrierDismissible,
    );
    _overlayManager.removeOverlay(OverlayType.dialog);
    return result;
  }

  /// Show a snackbar + auto-track the overlay.
  void showSmartSnackBar({required SnackBar snackBar, String? name}) {
    _overlayManager.addOverlay(OverlayType.snackBar, name: name);
    LoggerScreenEvent.instance.sendLog(name ?? '');
    ScaffoldMessenger.of(this).showSnackBar(snackBar).closed.then((_) {
      _overlayManager.removeOverlay(OverlayType.snackBar);
    });
  }

  /// Show a bottom sheet + auto-track the overlay.
  Future<T?> showSmartBottomSheet<T>({
    required WidgetBuilder builder,
    String? name,
    Color? barrierColor,
    Color? backgroundColor,
    bool isScrollControlled = false,
  }) async {
    _overlayManager.addOverlay(OverlayType.bottomSheet, name: name);
    LoggerScreenEvent.instance.sendLog(name ?? '');
    final result = await showModalBottomSheet<T>(
      context: this,
      builder: builder,
      barrierColor: barrierColor,
      backgroundColor: backgroundColor,
      isScrollControlled: isScrollControlled,
    );
    _overlayManager.removeOverlay(OverlayType.bottomSheet);
    return result;
  }

  /// Native factory id for the "large" native layout, switching by density.
  static String get largeNativeFactoryID => AdsFlags.instance.isFullAds
      ? AdFactory.topLargeNative.name
      : AdFactory.bottomLargeNative.name;

  // ── Native "Large" layout decorations ──
  static BoxDecoration get largeNativeDecorationTopFull => const BoxDecoration(
    borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
    border: Border(top: BorderSide(color: Colors.transparent, width: 2)),
  );

  static BoxDecoration get largeNativeDecorationTopNormal =>
      const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
        border: Border(top: BorderSide(color: Color(0xFF808080), width: 2)),
      );

  static BoxDecoration get largeNativeDecorationTopGlobal =>
      AdsFlags.instance.isFullAds
      ? largeNativeDecorationTopFull
      : largeNativeDecorationTopNormal;

  static AdButtonPosition get largeNativeAdButtonPosition =>
      AdsFlags.instance.isFullAds
      ? AdButtonPosition.top
      : AdButtonPosition.bottom;

  static double get largeNativeAdHeight => 270;

  // ── Native "Normal" layout decorations ──
  static BoxDecoration get normalNativeDecorationTopFull => const BoxDecoration(
    borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
    border: Border(top: BorderSide(color: Colors.transparent, width: 2)),
  );

  static BoxDecoration get normalNativeDecorationTopNormal =>
      const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
        border: Border(top: BorderSide(color: Color(0xFF808080), width: 2)),
      );

  static BoxDecoration get normalNativeDecorationAllFull => BoxDecoration(
    borderRadius: const BorderRadius.all(Radius.circular(10)),
    border: Border.all(color: Colors.transparent, width: 2),
  );

  static BoxDecoration get normalNativeDecorationAllNormal => BoxDecoration(
    color: Colors.white,
    borderRadius: const BorderRadius.all(Radius.circular(10)),
    border: Border.all(color: const Color(0xFF808080), width: 2),
  );

  static BoxDecoration get normalNativeDecorationAllGlobal =>
      AdsFlags.instance.isFullAds
      ? normalNativeDecorationAllFull
      : normalNativeDecorationAllNormal;

  static double get normalNativeAdHeight => 200;

  // ── Native "Small" layout decorations ──
  static BoxDecoration get smallNativeDecorationAllFull => BoxDecoration(
    borderRadius: const BorderRadius.all(Radius.circular(10)),
    border: Border.all(color: Colors.transparent, width: 2),
  );

  static BoxDecoration get smallNativeDecorationAllNormal => BoxDecoration(
    color: Colors.white,
    borderRadius: const BorderRadius.all(Radius.circular(10)),
    border: Border.all(color: const Color(0xFF808080), width: 2),
  );

  static BoxDecoration get smallNativeDecorationAllGlobal =>
      AdsFlags.instance.isFullAds
      ? smallNativeDecorationAllFull
      : smallNativeDecorationAllNormal;

  static double get smallNativeAdHeight => 70;

  // ── Banner layout ──
  static Border get borderBannerAdAll =>
      Border.all(color: Colors.transparent, width: 2);
}

extension AutoRouterStackExtension on BuildContext {
  /// Route name of the screen below the current one (the pop target).
  /// Returns null when the stack only has 1 route (root).
  String? get previousRouteName {
    final stack = router.stack;
    if (stack.length >= 2) {
      return stack[stack.length - 2].routeData.name;
    }
    return null;
  }

  /// Whether popping will land on [routeName].
  bool willPopTo(String routeName) {
    return previousRouteName == routeName;
  }

  /// Whether the current route equals [routeName].
  bool isCurrentRoute(String routeName) {
    return router.current.name == routeName;
  }
}

extension AdKeyNames on AdRemoteKeys {
  /// Maps an enum value to its remote-config string key.
  ///
  /// Kept as a hook so you can add a platform prefix if your remote config
  /// uses different keys per platform (Android vs iOS). By default no prefix
  /// is applied — the enum name is the key.
  ///
  /// EXAMPLE — platform-prefixed keys:
  ///   final prefix = Platform.isAndroid ? 'and_' : 'ios_';
  ///   return '$prefix$name';
  String get platformKey {
    // Default: the enum name is the remote-config key (no prefix).
    // Replace the body with a per-platform prefix if your remote config
    // uses different keys for Android vs iOS (uncomment the dart:io import
    // at the top of this file to use Platform.isAndroid).
    return name;
  }
}
