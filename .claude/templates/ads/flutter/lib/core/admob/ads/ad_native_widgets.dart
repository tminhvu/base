// lib/core/admob/ads/ad_native_widgets.dart
// ─────────────────────────────────────────────
// 📰 SmartNativeAd — auto-reloads once if controller is null
// ─────────────────────────────────────────────
//
// Smart Native Ad widget that reuses the controller allocated by AdManager.
//
// Show-rate strategy:
// - controller present → show now (no extra load)
// - controller == null → call AdManager.loadAd EXACTLY ONCE (lazy reload)
//   and listen on the stream → show when loaded
// - load failed → hide the slot (no infinite retry → avoid request spam)
//
// Pass [placement] so the widget knows which placement to reload.

import 'dart:async';
import 'package:auto_route/auto_route.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';
import 'ad_enums.dart';
import 'ad_manager.dart';
import 'ad_models.dart';
import 'ad_widgets.dart';
import 'loading/medium_ad_loading.dart';
import 'overlay_manager.dart';

class SmartNativeAd extends StatefulWidget {
  final NativeAdController? controller;
  final AdMobKeys? placement;
  final double height;
  final String factoryId;
  final OverlayManager? overlayManager;
  final Widget? loadingWidget;
  final bool maintainSizeOnError;
  final bool hasCloseButton;
  final bool showLoading;
  final VoidCallback? onFailed;
  final Function(Ad ad)? onLoaded;
  final AdRemoteKeys? explicitRemoteKey;

  // ── Container wrapper properties ──
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxDecoration? decoration;
  final Clip clipBehavior;

  /// Button position in the default loading widget (when loadingWidget null).
  final AdButtonPosition loadingButtonPosition;

  const SmartNativeAd({
    super.key,
    required this.controller,
    required this.height,
    this.placement,
    this.factoryId = 'bottomMediumNative',
    this.overlayManager,
    this.loadingWidget,
    this.maintainSizeOnError = false,
    this.hasCloseButton = false,
    this.showLoading = true,
    this.onFailed,
    this.onLoaded,
    this.explicitRemoteKey,
    this.padding,
    this.margin,
    this.decoration,
    this.clipBehavior = Clip.none,
    this.loadingButtonPosition = AdButtonPosition.bottom,
  });

  @override
  State<SmartNativeAd> createState() => _SmartNativeAdState();
}

class _SmartNativeAdState extends State<SmartNativeAd>
    with AutoRouteAwareStateMixin {
  late AdManager _adManager;
  StreamSubscription<AdState>? _adStateSub;
  ModalRoute<dynamic>? _currentRoute;

  /// Active controller — prefer the one passed in, fall back to the one
  /// reloaded from AdManager.
  NativeAdController? _activeController;

  /// Guard: allow reload exactly once per lifecycle.
  bool _hasTriedReload = false;

  /// True while loading → show the loading widget instead of shrink.
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _adManager = GetIt.I<AdManager>();

    // When a placement is given, always take the latest controller from
    // AdManager (source of truth) instead of widget.controller, which can
    // be STALE after a predictive reload (push → predictive load disposes
    // controllerA + creates controllerB → pop → didPopNext sets
    // controllerB → scroll away → state disposed → scroll back → NEW state
    // created → widget.controller still points at controllerA (disposed!)).
    if (widget.placement != null) {
      final latestController = _adManager.getNativeAdController(
        widget.placement!,
      );
      if (latestController != null) {
        _activeController = latestController;
      } else {
        final state = _adManager.getAdState(widget.placement!);
        if (state.status == AdStatus.loading) {
          _activeController = null;
          _isLoading = true;
          _hasTriedReload = true;
          _adStateSub?.cancel();
          _adStateSub = _adManager.getAdStateStream(widget.placement!).listen((
            s,
          ) {
            if (!mounted) return;
            if (s.status == AdStatus.loaded &&
                s.adObject is NativeAdController) {
              setState(() {
                _activeController = s.adObject as NativeAdController;
                _isLoading = false;
              });
              _adStateSub?.cancel();
              _adStateSub = null;
            } else if (s.status == AdStatus.loadFailed) {
              widget.onFailed?.call();
              if (_isLoading) setState(() => _isLoading = false);
              _adStateSub?.cancel();
              _adStateSub = null;
            }
          });
        } else {
          _activeController = null;
          _tryReloadOnce();
        }
      }
    } else {
      _activeController = widget.controller;
    }
  }

  @override
  void didPushNext() {
    super.didPushNext();
    // A new route pushed on top → null _activeController to remove the
    // AdWidget from the tree. Avoids "This AdWidget is already in the
    // Widget tree" when the new route uses the same NativeAdController.
    if (mounted) {
      setState(() {
        _activeController = null;
      });
    }
  }

  @override
  void didPopNext() {
    super.didPopNext();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.placement == null) return;

      // getNativeAdController() handles loaded/impression/clicked (all
      // valid for display) instead of checking AdStatus.loaded directly.
      final controller = _adManager.getNativeAdController(widget.placement!);
      if (controller != null) {
        setState(() {
          _activeController = controller;
        });
        return;
      }

      final state = _adManager.getAdState(widget.placement!);
      if (state.status == AdStatus.loading) {
        _isLoading = true;
        setState(() {});
        _adStateSub?.cancel();
        _adStateSub = _adManager.getAdStateStream(widget.placement!).listen((
          s,
        ) {
          if (!mounted) return;
          if (s.status == AdStatus.loaded && s.adObject is NativeAdController) {
            setState(() {
              _activeController = s.adObject as NativeAdController;
              _isLoading = false;
            });
            _adStateSub?.cancel();
            _adStateSub = null;
          } else if (s.status == AdStatus.loadFailed) {
            widget.onFailed?.call();
            if (_isLoading) setState(() => _isLoading = false);
            _adStateSub?.cancel();
            _adStateSub = null;
          }
        });
      } else {
        // Controller was disposed by the route that just popped (or
        // expired) → reset guard and try reload once.
        _hasTriedReload = false;
        setState(() => _isLoading = true);
        _tryReloadOnce();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _currentRoute = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(covariant SmartNativeAd oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.controller != oldWidget.controller) {
      _adStateSub?.cancel();
      _adStateSub = null;

      if (widget.controller != null) {
        _activeController = widget.controller;
        _hasTriedReload = false;
        setState(() {});
      } else if (!_hasTriedReload && widget.placement != null) {
        _activeController = null;
        _tryReloadOnce();
      }
    }
  }

  /// Call AdManager.loadAd EXACTLY ONCE and listen for the result.
  void _tryReloadOnce() {
    if (_hasTriedReload) return;
    _hasTriedReload = true;

    final placement = widget.placement!;

    if (!_adManager.isAdEnabled(
      placement,
      explicitRemoteKey: widget.explicitRemoteKey,
    )) {
      if (_isLoading) {
        _isLoading = false;
        if (mounted) {
          setState(() {});
        }
      }
      return;
    }

    debugPrint(
      '[SmartNativeAd] ♻️ Controller null → reload ${placement.adKey}',
    );

    _isLoading = true;

    _adManager.loadAd(
      placement,
      factoryId: widget.factoryId,
      explicitRemoteKey: widget.explicitRemoteKey,
    );

    _adStateSub?.cancel();
    _adStateSub = _adManager.getAdStateStream(placement).listen((state) {
      if (!mounted) return;

      if (state.status == AdStatus.loaded &&
          state.adObject is NativeAdController) {
        setState(() {
          _activeController = state.adObject as NativeAdController;
          _isLoading = false;
        });
        _adStateSub?.cancel();
        _adStateSub = null;
      } else if (state.status == AdStatus.loadFailed) {
        widget.onFailed?.call();
        if (_isLoading) setState(() => _isLoading = false);
        _adStateSub?.cancel();
        _adStateSub = null;
      }
    });
  }

  @override
  void dispose() {
    _adStateSub?.cancel();

    if (widget.placement != null) {
      final state = _adManager.getAdState(widget.placement!);
      final status = state.status;

      final bool isRoutePopping =
          _currentRoute != null && !_currentRoute!.isActive;

      if (isRoutePopping) {
        // Screen is being CLOSED (Back/Pop).
        // - Ad already SHOWN (impression/clicked) → dispose to clean up.
        // - Ad loading/loaded but NOT shown → KEEP it so a future load hits
        //   this ad and shows it immediately (predictive-load show rate).
        final bool isUnseenAd =
            status == AdStatus.loading || status == AdStatus.loaded;

        if (!isUnseenAd || state.isExpired) {
          debugPrint(
            '[SmartNativeAd] 🧹 Route popping → dispose shown/expired ad: '
            '${widget.placement!.adKey}',
          );
          _adManager.disposeAd(widget.placement!);
        } else {
          debugPrint(
            '[SmartNativeAd] 🛡️ Route popping → keep pre-loaded unseen ad: '
            '${widget.placement!.adKey}',
          );
        }
      } else {
        // Widget removed by SCROLLING a ListView (route still alive).
        final isWorkingState =
            status == AdStatus.loading ||
            status == AdStatus.loaded ||
            status == AdStatus.impression ||
            status == AdStatus.clicked;

        if (!isWorkingState || state.isExpired) {
          debugPrint(
            '[SmartNativeAd] 🧹 Dispose failed/expired controller '
            '(scrolled away): ${widget.placement!.adKey}',
          );
          _adManager.disposeAd(widget.placement!);
        }
      }
    }

    super.dispose();
  }

  bool get _hasContainerProps =>
      widget.padding != null ||
      widget.margin != null ||
      widget.decoration != null ||
      widget.clipBehavior != Clip.none;

  Widget _wrapContainer(Widget child) {
    if (!_hasContainerProps) return child;
    return Container(
      padding: widget.padding,
      margin: widget.margin,
      decoration: widget.decoration,
      clipBehavior: widget.clipBehavior,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_activeController == null) {
      if (_isLoading && widget.showLoading) {
        return SmartAdWidget(
          overlayManager: widget.overlayManager ?? GetIt.I<OverlayManager>(),
          adWidget: _wrapContainer(
            widget.loadingWidget ??
                SizedBox(
                  height: widget.height,
                  child: MyMediumAdLoading(
                    buttonPosition: widget.loadingButtonPosition,
                  ),
                ),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final adContent = MyNativeAd.control(
      controller: _activeController,
      height: widget.height,
      loadingWidget:
          widget.loadingWidget ??
          MyMediumAdLoading(buttonPosition: widget.loadingButtonPosition),
      maintainSizeOnError: widget.maintainSizeOnError,
      hasCloseButton: widget.hasCloseButton,
      showLoading: widget.showLoading,
      onFailed: widget.onFailed,
      onLoaded: widget.onLoaded,
    );

    return SmartAdWidget(
      key: ValueKey(identityHashCode(_activeController)),
      overlayManager: widget.overlayManager ?? GetIt.I<OverlayManager>(),
      adWidget: _wrapContainer(adContent),
    );
  }
}
