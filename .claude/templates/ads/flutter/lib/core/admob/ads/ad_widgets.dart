// lib/core/admob/ads/ad_widgets.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_widgets.dart — "Smart" ad wrapper widget                 ║
// ╚══════════════════════════════════════════════════════════════╝
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'overlay_manager.dart';

/// Wraps an ad widget and auto-hides it when an overlay
/// (Dialog/Snackbar/BottomSheet) is visible.
///
/// Mechanism: listens to [OverlayManager.isScreenClean]; when the screen is
/// "dirty" it collapses the ad's height to 0 + sets IgnorePointer = true so
/// the user can't accidentally tap it. The ad widget stays in the tree
/// (avoids "Ad.load not called" errors).
class SmartAdWidget extends StatelessWidget {
  const SmartAdWidget({
    super.key,
    required this.adWidget,
    required this.overlayManager,
  });
  final Widget adWidget;
  final OverlayManager overlayManager;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: overlayManager.isScreenClean,
      initialData: overlayManager.isCurrentlyClean,
      builder: (context, snapshot) {
        final isClean = snapshot.data ?? true;
        // Align(heightFactor: 0) + ClipRect instead of Visibility so the ad
        // is NOT removed from the tree (avoids "Ad.load not called"), while
        // its height collapses to 0 when hidden (no leftover gap).
        return ClipRect(
          child: Align(
            heightFactor: isClean ? 1.0 : 0.0,
            alignment: Alignment.topCenter,
            child: IgnorePointer(ignoring: !isClean, child: adWidget),
          ),
        );
      },
    );
  }
}
