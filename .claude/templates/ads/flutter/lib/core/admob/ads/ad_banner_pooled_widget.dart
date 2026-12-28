// lib/core/admob/ads/ad_banner_pooled_widget.dart
// ─────────────────────────────────────────────
// 🏊 PooledBannerAd — each instance owns its own controller
// ─────────────────────────────────────────────
//
// Banner Ad widget where each instance owns a private [BannerAdSlot] from
// [BannerAdPool] → a SEPARATE controller → never conflicts.
//
// vs SmartBannerAd:
// - ✅ many widgets with the same placement coexist (no crash)
// - ✅ no need to null the controller on push (each widget has its own)
// - ✅ uses standby pool + AdManager bridge → better show rate
// - ✅ ad stays in the tree (ClipRect + Align) → no "Ad.load not called"
//
// Usage:
// ```dart
// late final Widget _banner = const PooledBannerAd(
//   placement: AdMobKeys.bannerAll,
// );
// ```

import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';

import 'ad_banner_pool.dart';
import 'ad_enums.dart';
import 'ad_widgets.dart';
import 'loading/banner_ad_loading.dart';
import 'overlay_manager.dart';

class PooledBannerAd extends StatefulWidget {
  const PooledBannerAd({
    super.key,
    required this.placement,
    this.overlayManager,
    this.loadingWidget,
    this.backgroundColor,
    this.borderBanner,
    this.showLoading = true,
    this.explicitRemoteKey,
    this.canReloadOnPop,
    this.forceReloadOnPop = false,
  });

  final AdMobKeys placement;
  final OverlayManager? overlayManager;
  final Widget? loadingWidget;
  final Color? backgroundColor;
  final Border? borderBanner;
  final bool showLoading;
  final AdRemoteKeys? explicitRemoteKey;

  /// Optional guard for [didPopNext]. Return true → allow reload, false →
  /// skip. Use when the widget is in an inactive tab (IndexedStack, etc.).
  final bool Function()? canReloadOnPop;

  /// If true, always load a fresh ad on pop (don't keep the old one), and
  /// on dispose-by-route-pop don't preserve the controller into standby.
  final bool forceReloadOnPop;

  @override
  State<PooledBannerAd> createState() => _PooledBannerAdState();
}

class _PooledBannerAdState extends State<PooledBannerAd>
    with AutoRouteAwareStateMixin {
  late final BannerAdPool _pool;

  BannerAdSlot? _slot;

  StreamSubscription<BannerSlotState>? _slotSub;

  BannerAdController? _activeController;

  bool _isLoading = false;

  ModalRoute<dynamic>? _currentRoute;

  @override
  void initState() {
    super.initState();
    _pool = GetIt.I<BannerAdPool>();
    _acquireSlot();
  }

  void _acquireSlot() {
    _slot = _pool.acquireSlot(
      widget.placement,
      explicitRemoteKey: widget.explicitRemoteKey,
    );

    final state = _slot!.currentState;
    if (state.status == BannerSlotStatus.loaded && state.controller != null) {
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
            case BannerSlotStatus.loaded:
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
            case BannerSlotStatus.failed:
              setState(() {
                _activeController = null;
                _isLoading = false;
              });
              break;
            case BannerSlotStatus.loading:
            case BannerSlotStatus.idle:
              if (!_isLoading) {
                setState(() => _isLoading = true);
              }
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
      if (_currentRoute != null && !_currentRoute!.isCurrent) {
        debugPrint(
          '[PooledBannerAd] ⏭️ Route not current → skip didPopNext '
          'for slot ${_slot?.id}',
        );
        return;
      }

      if (widget.canReloadOnPop != null && !widget.canReloadOnPop!()) {
        debugPrint(
          '[PooledBannerAd] ⏭️ canReloadOnPop=false → skip didPopNext '
          'for slot ${_slot?.id}',
        );
        return;
      }

      final slot = _slot;
      if (slot == null) return;

      final state = slot.currentState;

      if (widget.forceReloadOnPop) {
        if (state.status == BannerSlotStatus.loading) {
          debugPrint(
            '[PooledBannerAd] ⏳ Slot ${slot.id} still loading, waiting...',
          );
          return;
        }
        debugPrint(
          '[PooledBannerAd] 🔄 forceReloadOnPop → reload slot ${slot.id}',
        );
        setState(() {
          _activeController = null;
          _isLoading = true;
        });
        _pool.reloadSlot(slot.id, explicitRemoteKey: widget.explicitRemoteKey);
        return;
      }

      if (state.status == BannerSlotStatus.loaded && state.controller != null) {
        if (!state.isExpired) {
          if (_activeController != state.controller) {
            setState(() {
              _activeController = state.controller;
            });
          }
        } else {
          debugPrint(
            '[PooledBannerAd] ⏰ Controller expired → reload slot ${slot.id}',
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
      } else if (state.status == BannerSlotStatus.loading) {
        debugPrint(
          '[PooledBannerAd] ⏳ Slot ${slot.id} still loading, waiting...',
        );
      } else {
        debugPrint(
          '[PooledBannerAd] 🔄 Controller gone → reload slot ${slot.id}',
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
              state.status == BannerSlotStatus.loading ||
              state.status == BannerSlotStatus.loaded;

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
      // Key on controller identity → rebuild when the controller changes →
      // avoids "This AdWidget is already in the Widget tree".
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
