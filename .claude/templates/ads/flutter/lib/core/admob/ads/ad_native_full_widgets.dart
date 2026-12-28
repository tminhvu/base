// lib/core/admob/ads/ad_native_full_widgets.dart
// ─────────────────────────────────────────────
// 📺 FullNativeAd — full-screen native ad (load once, show, close)
// ─────────────────────────────────────────────

import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';
import '../../../app/navigation/app_router.dart';
import 'ad_enums.dart';
import 'ad_lifecycle_observer.dart';
import 'ad_manager.dart';
import 'ad_models.dart';

/// OverlayEntry for the native full ad (global, at most one at a time).
OverlayEntry? _nativeFullOverlayEntry;

/// Show a full-screen native ad via an Overlay.
///
/// Behaves like an interstitial:
/// - Loads (or reuses a pre-loaded) controller from [AdManager]
/// - Shows as a full-screen OverlayEntry
/// - Closes after the countdown when the user taps close
/// - Disposes the controller on close
///
/// [placement] — AdMobKeys placement to load/get the controller.
/// [factoryId] — NativeAdFactory id (default: fullNative).
/// [onClosed] — when the ad was closed successfully.
/// [onExits] — when the ad couldn't show (disabled, load failed, etc.).
Future<void> showFullNativeAd({
  required AdMobKeys placement,
  String factoryId = 'fullNative',
  VoidCallback? onClosed,
  VoidCallback? onExits,
  VoidCallback? onAdClicked,
  AdRemoteKeys? explicitRemoteKey,
}) async {
  final adManager = GetIt.I<AdManager>();

  if (!adManager.isAdEnabled(placement, explicitRemoteKey: explicitRemoteKey)) {
    debugPrint('[FullNativeAd] 🚫 Ad disabled: ${placement.adKey}');
    onExits?.call();
    return;
  }

  final Completer<void> completer = Completer();
  _removeNativeFullOverlay();

  _nativeFullOverlayEntry = OverlayEntry(
    builder: (context) {
      return FullNativeAd(
        key: const Key('Full Native Ad'),
        placement: placement,
        factoryId: factoryId,
        explicitRemoteKey: explicitRemoteKey,
        onAdClicked: onAdClicked,
        onClose: () {
          onClosed?.call();
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
        onExits: () {
          onExits?.call();
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
      );
    },
  );

  try {
    final navigatorContext = GetIt.I<AppRouter>().navigatorKey.currentContext;
    if (navigatorContext == null) {
      debugPrint('[FullNativeAd] ❌ Navigator context is null');
      onExits?.call();
      if (!completer.isCompleted) completer.complete();
      return;
    }
    Overlay.of(navigatorContext).insert(_nativeFullOverlayEntry!);
    GetIt.I<AdLifecycleObserver>().onFullScreenAdShowing();
  } on Exception catch (e) {
    debugPrint('[FullNativeAd] ❌ Failed to insert overlay: $e');
    onExits?.call();
    if (!completer.isCompleted) completer.complete();
  }

  return completer.future;
}

/// Remove the current native full ad overlay (if any).
void _removeNativeFullOverlay() {
  try {
    _nativeFullOverlayEntry?.remove();
    _nativeFullOverlayEntry?.dispose();
    _nativeFullOverlayEntry = null;
  } on Exception catch (e) {
    debugPrint('[FullNativeAd] ⚠️ Error removing overlay: $e');
  }
}

/// Full-screen native ad widget.
///
/// Loads a controller from [AdManager] like an interstitial:
/// - Already loaded → use now
/// - Loading → wait on the stream
/// - Not loaded → trigger a new load
/// - Load failed → call onExits and close
class FullNativeAd extends StatefulWidget {
  const FullNativeAd({
    super.key,
    required this.placement,
    required this.onClose,
    required this.onExits,
    this.factoryId = 'fullNative',
    this.explicitRemoteKey,
    this.onAdClicked,
  });

  final AdMobKeys placement;
  final String factoryId;
  final VoidCallback onClose;
  final VoidCallback onExits;
  final AdRemoteKeys? explicitRemoteKey;
  final VoidCallback? onAdClicked;

  @override
  State<FullNativeAd> createState() => _FullNativeAdState();
}

class _FullNativeAdState extends State<FullNativeAd> {
  late final AdManager _adManager;
  NativeAdController? _controller;
  StreamSubscription<AdState>? _adStateSub;

  /// Countdown (seconds) before closing is allowed.
  int _countdown = 3;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _adManager = GetIt.I<AdManager>();
    _initController();
  }

  /// Get or load the controller from AdManager (same as inter load).
  void _initController() {
    final state = _adManager.getAdState(widget.placement);

    if (state.status == AdStatus.loaded &&
        !state.isExpired &&
        state.adObject is NativeAdController) {
      _controller = state.adObject as NativeAdController;
      _attachCallbacks();
      debugPrint(
        '[FullNativeAd] ✅ Using pre-loaded controller: '
        '${widget.placement.adKey}',
      );
    } else if (state.status == AdStatus.loading) {
      debugPrint(
        '[FullNativeAd] ⏳ Waiting for loading: ${widget.placement.adKey}',
      );
      _listenForLoad();
    } else {
      debugPrint(
        '[FullNativeAd] 🔄 Triggering new load: ${widget.placement.adKey}',
      );
      _adManager.loadAd(
        widget.placement,
        factoryId: widget.factoryId,
        explicitRemoteKey: widget.explicitRemoteKey,
      );
      _listenForLoad();
    }
  }

  /// Listen on the stream for loaded/failed.
  void _listenForLoad() {
    _adStateSub?.cancel();
    _adStateSub = _adManager.getAdStateStream(widget.placement).listen((state) {
      if (!mounted) return;

      if (state.status == AdStatus.loaded &&
          state.adObject is NativeAdController) {
        _controller = state.adObject as NativeAdController;
        _attachCallbacks();
        _adStateSub?.cancel();
        _adStateSub = null;
        setState(() {});
      } else if (state.status == AdStatus.loadFailed) {
        debugPrint('[FullNativeAd] ❌ Load failed: ${widget.placement.adKey}');
        _adStateSub?.cancel();
        _adStateSub = null;
        _closeAd(isExit: true);
      }
    });
  }

  /// Attach callbacks (impression → start countdown).
  void _attachCallbacks() {
    _controller
      ?..onAdFailedToLoad = (_, __) {
        _closeAd(isExit: true);
      }
      ..onAdClicked = (_) {
        GetIt.I<AdLifecycleObserver>().onFullScreenAdShowing();
        MyAds.instance.appLifecycleReactor?.setShouldShow(false);
        widget.onAdClicked?.call();
      }
      ..onAdImpression = (_) {
        _startCountdown();
      };
  }

  /// Count down 3 → 0, then allow closing.
  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
      }
    });
  }

  void _closeAd({bool isExit = false}) {
    _removeNativeFullOverlay();
    GetIt.I<AdLifecycleObserver>().onFullScreenAdDismissed();
    if (isExit) {
      widget.onExits();
    } else {
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) {
      return const DecoratedBox(
        decoration: BoxDecoration(color: Colors.white),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    final screenHeight = MediaQuery.of(context).size.height;

    return DecoratedBox(
      decoration: const BoxDecoration(color: Colors.white),
      child: Stack(
        children: [
          MyNativeAd.control(
            adKey: widget.key.toString(),
            height: screenHeight,
            controller: _controller,
            hasCloseButton: false,
            loadingWidget: const Center(child: CupertinoActivityIndicator()),
          ),
          Positioned(
            top: 16,
            right: 8,
            child: SafeArea(
              child: _NativeFullCloseButton(
                count: _countdown,
                onTap: () => _closeAd(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _adStateSub?.cancel();
    _countdownTimer?.cancel();

    _adManager.disposeAd(widget.placement);

    super.dispose();
  }
}

/// Close button for the native full ad with a countdown.
class _NativeFullCloseButton extends StatelessWidget {
  const _NativeFullCloseButton({required this.onTap, required this.count});

  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IgnorePointer(
          child: Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xff737373),
            ),
          ),
        ),
        if (count > 0)
          Positioned.fill(
            child: Center(
              child: Text(
                count.toString(),
                style: const TextStyle(
                  fontSize: 15,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          )
        else
          Positioned.fill(
            child: Center(
              child: GestureDetector(
                onTap: onTap,
                child: const Icon(
                  Icons.close,
                  color: Color(0xFFDADADA),
                  size: 15,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
