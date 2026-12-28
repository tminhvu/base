// lib/core/admob/ads/ad_lifecycle_observer.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_lifecycle_observer.dart — App lifecycle ⇄ ads behaviour  ║
// ║                                                              ║
// ║  NOTE: the original observer also ran app-specific security  ║
// ║  (PIN re-lock via SecurityRepository / AppLockCubit) and      ║
// ║  policy/splash route checks inside didChangeAppLifecycleState.║
// ║  ALL of that non-ads business was REMOVED. This file keeps    ║
// ║  only the lifecycle logic required for correct AD behaviour:  ║
// ║   • track system overlays (notification shade / perm dialog)  ║
// ║   • distinguish "resumed from a fullscreen ad" vs a real      ║
// ║     background→foreground resume                              ║
// ║   • delegate app-shortcut resume handling to ShortcutService  ║
// ╚══════════════════════════════════════════════════════════════╝

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../service/shortcut_service.dart';
import 'ad_enums.dart';
import 'overlay_manager.dart';

class AdLifecycleObserver extends WidgetsBindingObserver {
  AdLifecycleObserver(this.overlayManager, this.shortcutService);
  final OverlayManager overlayManager;
  final ShortcutService shortcutService;

  /// Distinguishes "resumed from an ad" vs a real background→foreground
  /// resume, so the app doesn't double-handle the resume event.
  bool _isFullScreenAdShowing = false;

  /// Call right before showing a fullscreen ad (interstitial/rewarded).
  void onFullScreenAdShowing() => _isFullScreenAdShowing = true;

  /// Call once the fullscreen ad has been dismissed.
  void onFullScreenAdDismissed() => _isFullScreenAdShowing = false;

  /// Whether the app is currently showing a fullscreen ad.
  ///
  /// Exposed so the host app's OWN lifecycle observer (where app-specific
  /// concerns like security re-lock live) can skip work when a resume was
  /// caused by closing an ad rather than a real background return.
  bool get isResumingFromAd => _isFullScreenAdShowing;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kDebugMode) {
      debugPrint('[LIFECYCLE] Current State: ${state.name}');
    }

    // inactive: system dialog up, notification shade pulled, app switcher,
    // etc. Track it as a system overlay so ads hide (avoid mis-taps).
    if (state == AppLifecycleState.inactive) {
      overlayManager.addOverlay(
        OverlayType.systemPermission,
        name: 'SYSTEM_OVERLAY_DETECTED',
      );
    } else if (state == AppLifecycleState.resumed) {
      overlayManager.removeOverlay(OverlayType.systemPermission);
    }

    if (state == AppLifecycleState.resumed) {
      // Let ShortcutService handle "resumed via app shortcut" navigation.
      shortcutService.handleOnResume();

      // Ignore the resume caused by closing a fullscreen ad.
      if (_isFullScreenAdShowing) {
        _isFullScreenAdShowing = false;
        if (kDebugMode) {
          debugPrint('[LIFECYCLE] Resumed from fullscreen ad → skipping');
        }
        return;
      }

      // ── TEMPLATE EXTENSION POINT ─────────────────────────────────────
      // The original app re-checked its PIN/security lock here on a real
      // resume. That is app business, not ads infra, so it was removed.
      // If you need it, do it in your OWN lifecycle observer and gate it
      // with [isResumingFromAd] to skip resumes triggered by closing ads.
    }
  }
}
