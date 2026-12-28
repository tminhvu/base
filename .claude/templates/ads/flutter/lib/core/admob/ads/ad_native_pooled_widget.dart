// lib/core/admob/ads/ad_native_pooled_widget.dart
// ─────────────────────────────────────────────
// 🏊 PooledNativeAd — each instance owns its own controller
// ─────────────────────────────────────────────
//
// Native Ad widget where each instance owns a private [NativeAdSlot] from
// [NativeAdPool] → a SEPARATE controller → never conflicts.
//
// vs SmartNativeAd:
// - ✅ many widgets with the same placement coexist (no crash)
// - ✅ no need to null the controller on push (each widget has its own)
// - ✅ uses standby pool + AdManager bridge → better show rate
// - ✅ ad stays in the tree (ClipRect + Align) → no "Ad.load not called"
//
// Usage:
// ```dart
// late final Widget _native = PooledNativeAd(
//   placement: AdMobKeys.nativeHome,
//   height: 265,
// );
// ```

import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';

import 'ad_enums.dart';
import 'ad_native_pool.dart';
import 'ad_widgets.dart';
import 'loading/medium_ad_loading.dart';
import 'overlay_manager.dart';

class PooledNativeAd extends StatefulWidget {
  const PooledNativeAd({
    super.key,
    required this.placement,
    required this.height,
    this.factoryId = 'bottomMediumNative',
    this.overlayManager,
    this.loadingWidget,
    this.maintainSizeOnError = false,
    this.hasCloseButton = false,
    this.showLoading = true,
    this.onFailed,
    this.onLoaded,
    this.onSlotAcquired,
    this.explicitRemoteKey,
    this.canReloadOnPop,
    this.forceReloadOnPop = false,
    this.padding,
    this.margin,
    this.decoration,
    this.clipBehavior = Clip.none,
    this.loadingButtonPosition = AdButtonPosition.bottom,
  });

  final AdMobKeys placement;
  final double height;
  final String factoryId;
  final OverlayManager? overlayManager;
  final Widget? loadingWidget;
  final bool maintainSizeOnError;
  final bool hasCloseButton;
  final bool showLoading;
  final VoidCallback? onFailed;
  final Function(Ad ad)? onLoaded;
  final ValueChanged<String>? onSlotAcquired;
  final AdRemoteKeys? explicitRemoteKey;

  /// Optional guard for [didPopNext]. Return true → allow reload, false →
  /// skip. Use when the widget is in an inactive tab (IndexedStack, etc.).
  final bool Function()? canReloadOnPop;

  /// If true, always load a fresh ad on pop (don't keep the old one), and
  /// on dispose-by-route-pop don't preserve the controller into standby.
  final bool forceReloadOnPop;

  // ── Container wrapper properties ──
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BoxDecoration? decoration;
  final Clip clipBehavior;

  /// Button position in the default loading widget (when loadingWidget null).
  final AdButtonPosition loadingButtonPosition;

  @override
  State<PooledNativeAd> createState() => _PooledNativeAdState();
}

class _PooledNativeAdState extends State<PooledNativeAd>
    with AutoRouteAwareStateMixin {
  late final NativeAdPool _pool;

  NativeAdSlot? _slot;

  StreamSubscription<NativeSlotState>? _slotSub;

  NativeAdController? _activeController;

  bool _isLoading = false;

  ModalRoute<dynamic>? _currentRoute;

  @override
  void initState() {
    super.initState();
    _pool = GetIt.I<NativeAdPool>();
    _acquireSlot();
    widget.onSlotAcquired?.call(_slot!.id);
  }

  void _acquireSlot() {
    _slot = _pool.acquireSlot(
      widget.placement,
      factoryId: widget.factoryId,
      explicitRemoteKey: widget.explicitRemoteKey,
    );

    final state = _slot!.currentState;
    if (state.status == AdStatus.loaded && state.controller != null) {
      _activeController = state.controller;
      _isLoading = false;
    } else {
      _isLoading = true;
    }

    _slotSub?.cancel();
    _slotSub = _slot!.stateStream
        .distinct(
          (a, b) =>
              a.status == b.status && identical(a.controller, b.controller),
        )
        .listen((state) {
          if (!mounted) return;

          switch (state.status) {
            case AdStatus.loaded:
              if (state.controller != null &&
                  _activeController != state.controller) {
                setState(() {
                  _activeController = state.controller;
                  _isLoading = false;
                });
              } else if (_isLoading) {
                setState(() => _isLoading = false);
              }
              break;
            case AdStatus.loadFailed:
              widget.onFailed?.call();
              setState(() {
                _activeController = null;
                _isLoading = false;
              });
              break;
            case AdStatus.loading:
            case AdStatus.init:
              if (!_isLoading) {
                setState(() => _isLoading = true);
              }
              break;
            default:
              // impression / clicked / shown / etc. → keep as-is.
              break;
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _currentRoute = ModalRoute.of(context);
  }

  // ─────────────────────────────────────────────
  // 🔙 didPopNext — when a route above pops back
  // ─────────────────────────────────────────────

  @override
  void didPopNext() {
    super.didPopNext();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Only proceed if THIS widget's route is now the topmost route.
      // Prevents reloading when a pop happens higher in the stack.
      if (_currentRoute != null && !_currentRoute!.isCurrent) {
        debugPrint(
          '[PooledNativeAd] ⏭️ Route not current → skip didPopNext '
          'for slot ${_slot?.id}',
        );
        return;
      }

      if (widget.canReloadOnPop != null && !widget.canReloadOnPop!()) {
        debugPrint(
          '[PooledNativeAd] ⏭️ canReloadOnPop=false → skip didPopNext '
          'for slot ${_slot?.id}',
        );
        return;
      }

      final slot = _slot;
      if (slot == null) return;

      final state = slot.currentState;

      if (widget.forceReloadOnPop) {
        if (state.status == AdStatus.loading) {
          debugPrint(
            '[PooledNativeAd] ⏳ Slot ${slot.id} still loading, waiting...',
          );
          return;
        }
        debugPrint(
          '[PooledNativeAd] 🔄 forceReloadOnPop → reload slot ${slot.id}',
        );
        setState(() {
          _activeController = null;
          _isLoading = true;
        });
        _pool.reloadSlot(slot.id, explicitRemoteKey: widget.explicitRemoteKey);
        return;
      }

      if (state.status == AdStatus.loaded && state.controller != null) {
        if (!state.isExpired) {
          if (_activeController != state.controller) {
            setState(() {
              _activeController = state.controller;
            });
          }
        } else {
          debugPrint(
            '[PooledNativeAd] ⏰ Controller expired → reload slot ${slot.id}',
          );
          setState(() {
            _activeController = null;
            _isLoading = true;
          });
          _pool.reloadSlot(
            slot.id,
            explicitRemoteKey: widget.explicitRemoteKey,
          );
        }
      } else if (state.status == AdStatus.loading) {
        debugPrint(
          '[PooledNativeAd] ⏳ Slot ${slot.id} still loading, waiting...',
        );
      } else {
        debugPrint(
          '[PooledNativeAd] 🔄 Controller gone → reload slot ${slot.id}',
        );
        setState(() {
          _activeController = null;
          _isLoading = true;
        });
        _pool.reloadSlot(slot.id, explicitRemoteKey: widget.explicitRemoteKey);
      }
    });
  }

  // ─────────────────────────────────────────────
  // 🗑️ Dispose — free the slot
  // ─────────────────────────────────────────────

  @override
  void dispose() {
    _slotSub?.cancel();

    if (_slot != null) {
      final isRoutePopping = _currentRoute != null && !_currentRoute!.isActive;

      if (isRoutePopping) {
        if (widget.forceReloadOnPop) {
          _pool.releaseSlot(_slot!.id, preserveController: false);
        } else {
          final state = _slot!.currentState;
          final isUnseen =
              state.status == AdStatus.loading ||
              state.status == AdStatus.loaded;

          _pool.releaseSlot(
            _slot!.id,
            preserveController: isUnseen && !state.isExpired,
          );
        }
      } else {
        // Removed by SCROLL/rebuild → keep controller in standby.
        _pool.releaseSlot(_slot!.id, preserveController: true);
      }
    }

    super.dispose();
  }

  // ─────────────────────────────────────────────
  // 🎨 Build
  // ─────────────────────────────────────────────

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
      // Key on controller identity → rebuild when the controller changes →
      // avoids "This AdWidget is already in the Widget tree".
      key: ValueKey(identityHashCode(_activeController)),
      overlayManager: widget.overlayManager ?? GetIt.I<OverlayManager>(),
      adWidget: _wrapContainer(adContent),
    );
  }
}
