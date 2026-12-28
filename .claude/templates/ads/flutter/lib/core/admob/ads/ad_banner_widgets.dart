// lib/core/admob/ads/ad_banner_widgets.dart
// ─────────────────────────────────────────────
// 📐 SmartBannerAd — auto-reloads once if controller is null
// ─────────────────────────────────────────────
//
// Smart Banner Ad widget that reuses the controller allocated by AdManager.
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
import 'loading/banner_ad_loading.dart';
import 'overlay_manager.dart';

class SmartBannerAd extends StatefulWidget {
  final BannerAdController? controller;
  final AdMobKeys? placement;
  final OverlayManager? overlayManager;
  final Widget? loadingWidget;
  final Color? backgroundColor;
  final Border? borderBanner;
  final bool showLoading;
  final AdRemoteKeys? explicitRemoteKey;

  const SmartBannerAd({
    super.key,
    required this.controller,
    this.placement,
    this.overlayManager,
    this.loadingWidget,
    this.backgroundColor,
    this.borderBanner,
    this.showLoading = true,
    this.explicitRemoteKey,
  });

  @override
  State<SmartBannerAd> createState() => _SmartBannerAdState();
}

class _SmartBannerAdState extends State<SmartBannerAd>
    with AutoRouteAwareStateMixin {
  late AdManager _adManager;
  StreamSubscription<AdState>? _adStateSub;
  StreamSubscription<AdState>? _clickSub;
  ModalRoute<dynamic>? _currentRoute;

  /// Active controller — prefer the one passed in, fall back to the one
  /// reloaded from AdManager.
  BannerAdController? _activeController;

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
    // be STALE after a predictive reload.
    if (widget.placement != null) {
      final latestController = _adManager.getBannerAdController(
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
                s.adObject is BannerAdController) {
              setState(() {
                _activeController = s.adObject as BannerAdController;
                _isLoading = false;
              });
              _adStateSub?.cancel();
              _adStateSub = null;
            } else if (s.status == AdStatus.loadFailed) {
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

    _listenForClick();
  }

  /// Listen for an ad click → auto-load a new controller.
  /// Uses a separate subscription so it doesn't clash with _adStateSub.
  void _listenForClick() {
    if (widget.placement == null) return;
    _clickSub?.cancel();
    _clickSub = _adManager
        .getController(widget.placement!)
        .stream
        .where((s) => s.status == AdStatus.clicked)
        .listen((s) {
          if (!mounted) return;
          debugPrint(
            '[SmartBannerAd] 👆 Ad clicked → reload '
            '${widget.placement!.adKey}',
          );
          setState(() => _activeController = null);
          _hasTriedReload = false;
          _tryReloadOnce();
        });
  }

  @override
  void didPopNext() {
    super.didPopNext();
    if (widget.placement != null) {
      final state = _adManager.getAdState(widget.placement!);
      if (state.status == AdStatus.loaded &&
          state.adObject is BannerAdController) {
        setState(() {
          _activeController = state.adObject as BannerAdController;
        });
      } else if (state.status == AdStatus.loading) {
        _isLoading = true;
        setState(() {});
        _adStateSub?.cancel();
        _adStateSub = _adManager.getAdStateStream(widget.placement!).listen((
          s,
        ) {
          if (!mounted) return;
          if (s.status == AdStatus.loaded && s.adObject is BannerAdController) {
            setState(() {
              _activeController = s.adObject as BannerAdController;
              _isLoading = false;
            });
            _adStateSub?.cancel();
            _adStateSub = null;
          } else if (s.status == AdStatus.loadFailed) {
            if (_isLoading) setState(() => _isLoading = false);
            _adStateSub?.cancel();
            _adStateSub = null;
          }
        });
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _currentRoute = ModalRoute.of(context);
  }

  @override
  void didUpdateWidget(covariant SmartBannerAd oldWidget) {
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
  ///
  /// Why once? Google computes show rate = impressions / requests. Loading
  /// without showing lowers show rate → lowers fill rate.
  void _tryReloadOnce() {
    if (_hasTriedReload) return;
    _hasTriedReload = true;

    final placement = widget.placement!;

    if (!_adManager.isAdEnabled(
      placement,
      explicitRemoteKey: widget.explicitRemoteKey,
    )) {
      return;
    }

    debugPrint(
      '[SmartBannerAd] ♻️ Controller null → reload ${placement.adKey}',
    );

    _isLoading = true;

    _adManager.loadAd(placement, explicitRemoteKey: widget.explicitRemoteKey);

    _adStateSub?.cancel();
    _adStateSub = _adManager.getAdStateStream(placement).listen((state) {
      if (!mounted) return;

      if (state.status == AdStatus.loaded &&
          state.adObject is BannerAdController) {
        setState(() {
          _activeController = state.adObject as BannerAdController;
          _isLoading = false;
        });
        _adStateSub?.cancel();
        _adStateSub = null;
      } else if (state.status == AdStatus.loadFailed) {
        if (_isLoading) setState(() => _isLoading = false);
        _adStateSub?.cancel();
        _adStateSub = null;
      }
    });
  }

  @override
  void dispose() {
    _adStateSub?.cancel();
    _clickSub?.cancel();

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
            '[SmartBannerAd] 🧹 Route popping → dispose shown/expired ad: '
            '${widget.placement!.adKey}',
          );
          _adManager.disposeAd(widget.placement!);
        } else {
          debugPrint(
            '[SmartBannerAd] 🛡️ Route popping → keep pre-loaded unseen ad: '
            '${widget.placement!.adKey}',
          );
        }
      } else {
        // Widget removed by SCROLLING a ListView (route still alive).
        // Keep all working states (incl. impression/clicked) so scrolling
        // back is smooth and doesn't re-load.
        final isWorkingState =
            status == AdStatus.loading ||
            status == AdStatus.loaded ||
            status == AdStatus.impression ||
            status == AdStatus.clicked;

        if (!isWorkingState || state.isExpired) {
          debugPrint(
            '[SmartBannerAd] 🧹 Dispose failed/expired controller '
            '(scrolled away): ${widget.placement!.adKey}',
          );
          _adManager.disposeAd(widget.placement!);
        }
      }
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_activeController == null) {
      if (_isLoading && widget.showLoading) {
        return SmartAdWidget(
          overlayManager: widget.overlayManager ?? GetIt.I<OverlayManager>(),
          adWidget: widget.loadingWidget ?? const BannerAdLoading(),
        );
      }
      return const SizedBox.shrink();
    }

    return SmartAdWidget(
      key: ValueKey(identityHashCode(_activeController)),
      overlayManager: widget.overlayManager ?? GetIt.I<OverlayManager>(),
      adWidget: SizedBox(
        width: double.infinity,
        child: MyBannerAd.control(
          controller: _activeController,
          loadingWidget: widget.loadingWidget ?? const BannerAdLoading(),
          backgroundColor: widget.backgroundColor,
          borderBanner: widget.borderBanner,
          showLoading: widget.showLoading,
        ),
      ),
    );
  }
}
