// lib/core/admob/ads/ad_banner_pool.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_banner_pool.dart — Pool of many BannerAdControllers      ║
// ║  Lets multiple banner widgets coexist in the widget tree.    ║
// ╚══════════════════════════════════════════════════════════════╝
//
// Problem: AdManager keeps only ONE BannerAdController per placement. If
// several screens use the same placement they'd share one ad object →
// crash "This AdWidget is already in the Widget tree".
//
// Solution: BannerAdPool creates a SEPARATE controller per widget instance.
// Each widget owns one [BannerAdSlot] with a unique controller.
//
// Show-rate strategy:
// - Standby pool: pre-loaded controllers waiting to be acquired
// - Bridge from AdManager: reuse the coordinator's predictive load
// - Pre-warm: load ahead for routes about to be navigated to
// - Preserve on dispose: keep unseen controllers in standby

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:get_it/get_it.dart';

import '../service/internet_service.dart';
import 'ad_enums.dart';
import 'ad_manager.dart';
import 'ad_models.dart';

// ─────────────────────────────────────────────
// 📊 Enums & Models
// ─────────────────────────────────────────────

enum BannerSlotStatus { idle, loading, loaded, failed }

/// Immutable snapshot of one slot's state.
class BannerSlotState {
  const BannerSlotState({
    required this.status,
    this.controller,
    this.loadedTime,
  });

  final BannerSlotStatus status;
  final BannerAdController? controller;
  final DateTime? loadedTime;

  /// Ad expires 4 hours after load (per Google's policy).
  bool get isExpired =>
      loadedTime != null && DateTime.now().difference(loadedTime!).inHours >= 4;
}

/// Wrapper for a controller currently sitting in the standby pool.
class _StandbyEntry {
  _StandbyEntry(this.controller, this.loadedTime);
  final BannerAdController controller;
  final DateTime loadedTime;

  bool get isExpired => DateTime.now().difference(loadedTime).inHours >= 4;
}

// ─────────────────────────────────────────────
// 🎰 BannerAdSlot — exactly one display position
// ─────────────────────────────────────────────

/// One unique banner ad display position.
///
/// Each [PooledBannerAd] widget owns exactly one slot. The slot has its own
/// BehaviorSubject → the widget listens for state changes.
class BannerAdSlot {
  BannerAdSlot({required this.id, required this.placement})
    : _stateSubject = BehaviorSubject<BannerSlotState>.seeded(
        const BannerSlotState(status: BannerSlotStatus.idle),
      );

  final String id;
  final AdMobKeys placement;
  final BehaviorSubject<BannerSlotState> _stateSubject;

  Stream<BannerSlotState> get stateStream => _stateSubject.stream;

  BannerSlotState get currentState => _stateSubject.value;

  BannerAdController? get controller => currentState.controller;

  void _emit(BannerSlotState state) {
    if (!_stateSubject.isClosed) {
      _stateSubject.add(state);
    }
  }

  void _close() {
    if (!_stateSubject.isClosed) {
      _stateSubject.close();
    }
  }
}

// ─────────────────────────────────────────────
// 🏊 BannerAdPool — manages controllers
// ─────────────────────────────────────────────

/// Pool of many [BannerAdController]s for the same placement.
///
/// Register in GetIt:
/// ```dart
/// GetIt.I.registerSingleton<BannerAdPool>(
///   BannerAdPool(GetIt.I<AdManager>()),
/// );
/// ```
///
/// Use the [PooledBannerAd] widget (instead of SmartBannerAd).
class BannerAdPool {
  BannerAdPool(this._adManager);

  final AdManager _adManager;
  int _slotCounter = 0;

  final Map<String, BannerAdSlot> _activeSlots = {};

  final Map<AdMobKeys, List<_StandbyEntry>> _standbyControllers = {};

  final Map<String, StreamSubscription<AdState>> _adManagerWaitSubs = {};

  String _generateSlotId() => 'banner_slot_${++_slotCounter}';

  bool _hasInternet() {
    try {
      return GetIt.I<InternetService>().isCurrentlyConnected;
    } catch (_) {
      return true;
    }
  }

  // ─────────────────────────────────────────────
  // 🎯 Acquire — get a new slot
  // ─────────────────────────────────────────────

  /// Get a new slot with its own controller.
  ///
  /// Resolution order: standby → AdManager bridge → wait AdManager → load.
  BannerAdSlot acquireSlot(
    AdMobKeys placement, {
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final slot = BannerAdSlot(id: _generateSlotId(), placement: placement);
    _activeSlots[slot.id] = slot;

    _cleanExpiredStandby(placement);

    final standby = _standbyControllers[placement];
    if (standby != null && standby.isNotEmpty) {
      final entry = standby.removeAt(0);
      slot._emit(
        BannerSlotState(
          status: BannerSlotStatus.loaded,
          controller: entry.controller,
          loadedTime: entry.loadedTime,
        ),
      );
      debugPrint(
        '[BannerAdPool] ♻️ Reused standby → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return slot;
    }

    final adMgrController = _tryTakeFromAdManager(placement);
    if (adMgrController != null) {
      slot._emit(
        BannerSlotState(
          status: BannerSlotStatus.loaded,
          controller: adMgrController,
          loadedTime: DateTime.now(),
        ),
      );
      debugPrint(
        '[BannerAdPool] 🌉 Bridged from AdManager → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return slot;
    }

    final adMgrState = _adManager.getAdState(placement);
    if (adMgrState.status == AdStatus.loading) {
      slot._emit(const BannerSlotState(status: BannerSlotStatus.loading));
      _waitForAdManager(slot, placement, explicitRemoteKey: explicitRemoteKey);
      debugPrint(
        '[BannerAdPool] ⏳ Waiting for AdManager → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return slot;
    }

    _loadForSlot(slot, explicitRemoteKey: explicitRemoteKey);
    return slot;
  }

  // ─────────────────────────────────────────────
  // 🌉 Bridge — take a controller from AdManager
  // ─────────────────────────────────────────────

  /// Take a loaded controller from AdManager and transfer ownership.
  /// Resets AdManager state to init (does NOT dispose the controller).
  BannerAdController? _tryTakeFromAdManager(AdMobKeys placement) {
    final controller = _adManager.getBannerAdController(placement);
    if (controller == null) {
      return null;
    }

    _adManager.getController(placement).add(AdState(status: AdStatus.init));

    debugPrint(
      '[BannerAdPool] 🎯 Took controller from AdManager: ${placement.adKey}',
    );
    return controller;
  }

  /// Wait for AdManager to finish loading → take the controller.
  /// If AdManager fails → load fresh.
  void _waitForAdManager(
    BannerAdSlot slot,
    AdMobKeys placement, {
    AdRemoteKeys? explicitRemoteKey,
  }) {
    _adManagerWaitSubs[slot.id]?.cancel();

    StreamSubscription<AdState>? sub;
    sub = _adManager.getAdStateStream(placement).listen((state) {
      if (!_activeSlots.containsKey(slot.id)) {
        sub?.cancel();
        _adManagerWaitSubs.remove(slot.id);
        return;
      }

      if (state.status == AdStatus.loaded &&
          state.adObject is BannerAdController) {
        sub?.cancel();
        _adManagerWaitSubs.remove(slot.id);

        final controller = _tryTakeFromAdManager(placement);
        if (controller != null) {
          slot._emit(
            BannerSlotState(
              status: BannerSlotStatus.loaded,
              controller: controller,
              loadedTime: DateTime.now(),
            ),
          );
        } else {
          _loadForSlot(slot, explicitRemoteKey: explicitRemoteKey);
        }
      } else if (state.status == AdStatus.loadFailed) {
        sub?.cancel();
        _adManagerWaitSubs.remove(slot.id);

        _loadForSlot(slot, explicitRemoteKey: explicitRemoteKey);
      }
    });

    _adManagerWaitSubs[slot.id] = sub;
  }

  // ─────────────────────────────────────────────
  // 📥 Load — new controller for a slot
  // ─────────────────────────────────────────────

  void _loadForSlot(BannerAdSlot slot, {AdRemoteKeys? explicitRemoteKey}) {
    final placement = slot.placement;

    if (!_hasInternet()) {
      debugPrint(
        '[BannerAdPool] 📴 No internet → skip load ${placement.adKey}',
      );
      slot._emit(const BannerSlotState(status: BannerSlotStatus.failed));
      return;
    }

    if (!_adManager.isAdEnabled(
      placement,
      explicitRemoteKey: explicitRemoteKey,
    )) {
      debugPrint('[BannerAdPool] 🚫 Ad disabled: ${placement.adKey}');
      slot._emit(const BannerSlotState(status: BannerSlotStatus.failed));
      return;
    }

    final adFloors = _adManager.getAdFloors(placement);
    if (adFloors.isEmpty) {
      debugPrint('[BannerAdPool] ⚠️ No ad floors: ${placement.adKey}');
      slot._emit(const BannerSlotState(status: BannerSlotStatus.failed));
      return;
    }

    debugPrint(
      '[BannerAdPool] 📐 Loading banner → slot ${slot.id}: '
      '${placement.adKey}',
    );

    slot._emit(const BannerSlotState(status: BannerSlotStatus.loading));

    final controller = BannerAdController(
      adFloors: adFloors,
      adKey: placement.adKey,
    );

    controller
      ..onLoaded = (ad) {
        if (!_activeSlots.containsKey(slot.id)) {
          _standbyControllers.putIfAbsent(placement, () => []);
          _standbyControllers[placement]!.add(
            _StandbyEntry(controller, DateTime.now()),
          );
          debugPrint(
            '[BannerAdPool] ✅ Loaded but slot released → standby: '
            '${placement.adKey}',
          );
          return;
        }
        debugPrint(
          '[BannerAdPool] ✅ Loaded → slot ${slot.id}: ${placement.adKey}',
        );
        slot._emit(
          BannerSlotState(
            status: BannerSlotStatus.loaded,
            controller: controller,
            loadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        debugPrint(
          '[BannerAdPool] ❌ Load failed → slot ${slot.id}: ${error.message}',
        );
        if (_activeSlots.containsKey(slot.id)) {
          slot._emit(const BannerSlotState(status: BannerSlotStatus.failed));
        }
      }
      ..onAdClicked = (ad) {
        debugPrint('[BannerAdPool] 👆 Clicked → slot ${slot.id}');
      }
      ..onAdImpression = (ad) {
        debugPrint('[BannerAdPool] 👁️ Impression → slot ${slot.id}');
      };

    controller.load();
  }

  // ─────────────────────────────────────────────
  // 🔄 Reload — re-load a controller for an existing slot
  // ─────────────────────────────────────────────

  void reloadSlot(String slotId, {AdRemoteKeys? explicitRemoteKey}) {
    final slot = _activeSlots[slotId];
    if (slot == null) {
      return;
    }

    final placement = slot.placement;

    final oldController = slot.currentState.controller;
    if (oldController != null) {
      _disposeController(oldController);
    }

    slot._emit(const BannerSlotState(status: BannerSlotStatus.idle));

    _cleanExpiredStandby(placement);

    final standby = _standbyControllers[placement];
    if (standby != null && standby.isNotEmpty) {
      final entry = standby.removeAt(0);
      slot._emit(
        BannerSlotState(
          status: BannerSlotStatus.loaded,
          controller: entry.controller,
          loadedTime: entry.loadedTime,
        ),
      );
      debugPrint(
        '[BannerAdPool] ♻️ Reused standby on reload → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return;
    }

    final adMgrController = _tryTakeFromAdManager(placement);
    if (adMgrController != null) {
      slot._emit(
        BannerSlotState(
          status: BannerSlotStatus.loaded,
          controller: adMgrController,
          loadedTime: DateTime.now(),
        ),
      );
      debugPrint(
        '[BannerAdPool] 🌉 Bridged from AdManager on reload → '
        'slot ${slot.id}: ${placement.adKey}',
      );
      return;
    }

    final adMgrState = _adManager.getAdState(placement);
    if (adMgrState.status == AdStatus.loading) {
      slot._emit(const BannerSlotState(status: BannerSlotStatus.loading));
      _waitForAdManager(slot, placement, explicitRemoteKey: explicitRemoteKey);
      return;
    }

    _loadForSlot(slot, explicitRemoteKey: explicitRemoteKey);
  }

  // ─────────────────────────────────────────────
  // 🗑️ Release — free a slot
  // ─────────────────────────────────────────────

  /// Free a slot.
  ///
  /// [preserveController]: if true, move an unseen controller into standby
  /// so another widget can reuse it (optimizes show rate).
  void releaseSlot(String slotId, {bool preserveController = false}) {
    _adManagerWaitSubs[slotId]?.cancel();
    _adManagerWaitSubs.remove(slotId);

    final slot = _activeSlots.remove(slotId);
    if (slot == null) {
      return;
    }

    final state = slot.currentState;
    final controller = state.controller;

    if (controller != null && preserveController && !state.isExpired) {
      _standbyControllers.putIfAbsent(slot.placement, () => []);
      _standbyControllers[slot.placement]!.add(
        _StandbyEntry(controller, state.loadedTime ?? DateTime.now()),
      );
      debugPrint(
        '[BannerAdPool] 🛡️ Preserved → standby: ${slot.placement.adKey}',
      );
    } else if (controller != null) {
      _disposeController(controller);
      debugPrint(
        '[BannerAdPool] 🧹 Disposed controller: ${slot.placement.adKey}',
      );
    }

    slot._close();
  }

  // ─────────────────────────────────────────────
  // 🔥 Pre-warm — load ahead for future routes
  // ─────────────────────────────────────────────

  void preWarm(
    AdMobKeys placement, {
    int count = 1,
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final existing = _standbyControllers[placement]?.length ?? 0;
    final needed = count - existing;
    if (needed <= 0) {
      return;
    }

    for (int i = 0; i < needed; i++) {
      _loadStandby(placement, explicitRemoteKey: explicitRemoteKey);
    }
  }

  void _loadStandby(AdMobKeys placement, {AdRemoteKeys? explicitRemoteKey}) {
    if (!_hasInternet()) {
      return;
    }
    if (!_adManager.isAdEnabled(
      placement,
      explicitRemoteKey: explicitRemoteKey,
    )) {
      return;
    }

    final adFloors = _adManager.getAdFloors(placement);
    if (adFloors.isEmpty) {
      return;
    }

    debugPrint('[BannerAdPool] 🔥 Pre-warming standby: ${placement.adKey}');

    final controller = BannerAdController(
      adFloors: adFloors,
      adKey: placement.adKey,
    );

    controller
      ..onLoaded = (ad) {
        _standbyControllers.putIfAbsent(placement, () => []);
        _standbyControllers[placement]!.add(
          _StandbyEntry(controller, DateTime.now()),
        );
        debugPrint('[BannerAdPool] ✅ Standby loaded: ${placement.adKey}');
      }
      ..onAdFailedToLoad = (ad, error) {
        debugPrint('[BannerAdPool] ❌ Standby load failed: ${error.message}');
      };

    controller.load();
  }

  // ─────────────────────────────────────────────
  // 🧹 Cleanup helpers
  // ─────────────────────────────────────────────

  void _cleanExpiredStandby(AdMobKeys placement) {
    final standby = _standbyControllers[placement];
    if (standby == null || standby.isEmpty) {
      return;
    }

    standby.removeWhere((entry) {
      if (entry.isExpired) {
        _disposeController(entry.controller);
        debugPrint(
          '[BannerAdPool] 🧹 Cleaned expired standby: ${placement.adKey}',
        );
        return true;
      }
      return false;
    });
  }

  /// Null callbacks + dispose (avoid ghost callbacks after dispose).
  void _disposeController(BannerAdController controller) {
    controller.onLoaded = null;
    controller.onAdFailedToLoad = null;
    controller.onAdClicked = null;
    controller.onAdImpression = null;
    controller.dispose();
  }

  /// Dispose the whole pool (app shutdown).
  void disposeAll() {
    for (final sub in _adManagerWaitSubs.values) {
      sub.cancel();
    }
    _adManagerWaitSubs.clear();

    for (final slot in _activeSlots.values) {
      final controller = slot.controller;
      if (controller != null) {
        _disposeController(controller);
      }
      slot._close();
    }
    _activeSlots.clear();

    for (final entries in _standbyControllers.values) {
      for (final entry in entries) {
        _disposeController(entry.controller);
      }
    }
    _standbyControllers.clear();
  }
}
