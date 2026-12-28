// lib/core/admob/ads/ad_native_pool.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_native_pool.dart — Pool of many NativeAdControllers      ║
// ║  Lets multiple native widgets coexist in the widget tree.    ║
// ╚══════════════════════════════════════════════════════════════╝
//
// Problem: AdManager keeps only ONE NativeAdController per placement. If
// several screens use the same placement they'd share one ad object →
// crash "This AdWidget is already in the Widget tree".
//
// Solution: NativeAdPool creates a SEPARATE controller per widget instance.
// Each widget owns one [NativeAdSlot] with a unique controller.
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
import 'package:rxdart/rxdart.dart';

import '../service/internet_service.dart';
import 'ad_enums.dart';
import 'ad_manager.dart';
import 'ad_models.dart';

// ─────────────────────────────────────────────
// 📊 Models
// ─────────────────────────────────────────────

/// Immutable snapshot of one slot's state.
///
/// Reuses [AdStatus] from flutter_ads to stay consistent with [AdManager].
class NativeSlotState {
  const NativeSlotState({
    required this.status,
    this.controller,
    this.loadedTime,
  });

  final AdStatus status;
  final NativeAdController? controller;
  final DateTime? loadedTime;

  /// Ad expires 4 hours after load (per Google's policy).
  bool get isExpired =>
      loadedTime != null && DateTime.now().difference(loadedTime!).inHours >= 4;
}

/// Standby pool key — grouped by (placement + factoryId) since the same
/// placement with a different factoryId is a different layout.
@immutable
class _StandbyKey {
  const _StandbyKey(this.placement, this.factoryId);
  final AdMobKeys placement;
  final String factoryId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _StandbyKey &&
          placement == other.placement &&
          factoryId == other.factoryId;

  @override
  int get hashCode => Object.hash(placement, factoryId);
}

class _StandbyEntry {
  _StandbyEntry(this.controller, this.loadedTime);
  final NativeAdController controller;
  final DateTime loadedTime;

  bool get isExpired => DateTime.now().difference(loadedTime).inHours >= 4;
}

// ─────────────────────────────────────────────
// 🎰 NativeAdSlot — exactly one display position
// ─────────────────────────────────────────────

/// One unique native ad display position.
///
/// Each [PooledNativeAd] widget owns exactly one slot.
class NativeAdSlot {
  NativeAdSlot({
    required this.id,
    required this.placement,
    required this.factoryId,
  }) : _stateSubject = BehaviorSubject<NativeSlotState>.seeded(
         const NativeSlotState(status: AdStatus.init),
       );

  final String id;
  final AdMobKeys placement;
  final String factoryId;
  final BehaviorSubject<NativeSlotState> _stateSubject;

  Stream<NativeSlotState> get stateStream => _stateSubject.stream;

  NativeSlotState get currentState => _stateSubject.value;

  NativeAdController? get controller => currentState.controller;

  void _emit(NativeSlotState state) {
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
// 🏊 NativeAdPool — manages controllers
// ─────────────────────────────────────────────

/// Pool of many [NativeAdController]s for the same placement.
///
/// Register in GetIt:
/// ```dart
/// GetIt.I.registerSingleton<NativeAdPool>(
///   NativeAdPool(GetIt.I<AdManager>()),
/// );
/// ```
///
/// Use the [PooledNativeAd] widget (instead of SmartNativeAd).
class NativeAdPool {
  NativeAdPool(this._adManager);

  final AdManager _adManager;
  int _slotCounter = 0;

  final Map<String, NativeAdSlot> _activeSlots = {};

  final Map<_StandbyKey, List<_StandbyEntry>> _standbyControllers = {};

  final Map<String, StreamSubscription<AdState>> _adManagerWaitSubs = {};

  String _generateSlotId() => 'native_slot_${++_slotCounter}';

  bool _hasInternet() {
    try {
      return GetIt.I<InternetService>().isCurrentlyConnected;
    } catch (_) {
      return true;
    }
  }

  // ─────────────────────────────────────────────
  // 👁️ Observe — inspect slot state
  // ─────────────────────────────────────────────

  NativeSlotState? getSlotState(String slotId) {
    return _activeSlots[slotId]?.currentState;
  }

  Stream<NativeSlotState>? getSlotStateStream(String slotId) {
    return _activeSlots[slotId]?.stateStream;
  }

  List<NativeAdSlot> getSlotsByPlacement(AdMobKeys placement) {
    return _activeSlots.values
        .where((slot) => slot.placement == placement)
        .toList();
  }

  NativeAdSlot? getFirstSlot(AdMobKeys placement) {
    for (final slot in _activeSlots.values) {
      if (slot.placement == placement) return slot;
    }
    return null;
  }

  /// Combined stream of ALL active slots for a placement.
  Stream<Map<String, NativeSlotState>> allSlotsStream(AdMobKeys placement) {
    final slots = getSlotsByPlacement(placement);
    if (slots.isEmpty) return const Stream.empty();

    return Rx.combineLatest<NativeSlotState, Map<String, NativeSlotState>>(
      slots.map((s) => s.stateStream),
      (states) {
        final map = <String, NativeSlotState>{};
        for (var i = 0; i < slots.length; i++) {
          map[slots[i].id] = states[i];
        }
        return map;
      },
    );
  }

  bool hasLoadedSlot(AdMobKeys placement) {
    return _activeSlots.values.any(
      (slot) =>
          slot.placement == placement &&
          slot.currentState.status == AdStatus.loaded &&
          !slot.currentState.isExpired,
    );
  }

  int get activeSlotCount => _activeSlots.length;

  int get standbyCount =>
      _standbyControllers.values.fold(0, (sum, list) => sum + list.length);

  // ─────────────────────────────────────────────
  // 🚀 Smart Native Check Navigation
  // ─────────────────────────────────────────────

  final Map<AdMobKeys, int> _clickAttempts = {};

  /// Placements in the wait window — clicks during it are ignored.
  final Set<AdMobKeys> _waitingKeys = {};

  final Map<AdMobKeys, int> _navGeneration = {};

  int _nextNavGen(AdMobKeys key) {
    _navGeneration[key] = (_navGeneration[key] ?? 0) + 1;
    return _navGeneration[key]!;
  }

  bool _isNavGenValid(AdMobKeys key, int gen) => _navGeneration[key] == gen;

  /// Check native ad slot state before navigating.
  ///
  /// - No loading/loaded slot → navigate now
  /// - Has loading/loaded:
  ///   - in wait window → ignore the click
  ///   - 1st click → wait [waitLimit]
  ///   - post-timeout click → force navigate
  Future<void> smartNativeCheckNavigation({
    required List<AdMobKeys> placements,
    required VoidCallback onNavigation,
    Duration waitLimit = const Duration(milliseconds: 3000),
    bool autoNavigateOnTimeout = false,
  }) async {
    if (placements.isEmpty) {
      onNavigation();
      return;
    }

    final clickKey = placements.first;

    if (_waitingKeys.contains(clickKey)) {
      debugPrint('[NativeAdPool] 🚫 Still waiting → ignore click');
      return;
    }

    if (!_hasInternet()) {
      debugPrint('[NativeAdPool] 📴 No internet → navigate');
      onNavigation();
      return;
    }

    final slots = <NativeAdSlot>[];
    for (final p in placements) {
      slots.addAll(getSlotsByPlacement(p));
    }

    if (slots.isEmpty) {
      debugPrint('[NativeAdPool] 🔄 No active slots → navigate');
      onNavigation();
      return;
    }

    final hasPending = slots.any((s) {
      final status = s.currentState.status;
      return status == AdStatus.loading || status == AdStatus.loaded;
    });

    if (!hasPending) {
      debugPrint('[NativeAdPool] ✅ No pending slots → navigate');
      onNavigation();
      return;
    }

    _clickAttempts.putIfAbsent(clickKey, () => 0);

    if (_clickAttempts[clickKey]! >= 1) {
      debugPrint('[NativeAdPool] FORCE NAV: Post-timeout click → navigate');
      _clickAttempts[clickKey] = 0;
      onNavigation();
      return;
    }

    debugPrint(
      '[NativeAdPool] WAITING: Pending slots detected. Waiting $waitLimit...',
    );

    _waitingKeys.add(clickKey);
    final gen = _nextNavGen(clickKey);

    Future.delayed(waitLimit, () {
      _waitingKeys.remove(clickKey);

      if (!_isNavGenValid(clickKey, gen)) return;

      if (autoNavigateOnTimeout) {
        _clickAttempts[clickKey] = 0;
        debugPrint('[NativeAdPool] ⏱️ Timeout → navigate');
        onNavigation();
      } else {
        _clickAttempts[clickKey] = 1;
        debugPrint('[NativeAdPool] ⏱️ Timeout → marked for next click');
      }
    });
  }

  // ─────────────────────────────────────────────
  // 🎯 Acquire — get a new slot
  // ─────────────────────────────────────────────

  /// Get a new slot with its own controller.
  ///
  /// Resolution order: standby → AdManager bridge → wait AdManager → load.
  NativeAdSlot acquireSlot(
    AdMobKeys placement, {
    String factoryId = 'bottomMediumNative',
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final slot = NativeAdSlot(
      id: _generateSlotId(),
      placement: placement,
      factoryId: factoryId,
    );
    _activeSlots[slot.id] = slot;

    final standbyKey = _StandbyKey(placement, factoryId);

    _cleanExpiredStandby(standbyKey);

    final standby = _standbyControllers[standbyKey];
    if (standby != null && standby.isNotEmpty) {
      final entry = standby.removeAt(0);
      slot._emit(
        NativeSlotState(
          status: AdStatus.loaded,
          controller: entry.controller,
          loadedTime: entry.loadedTime,
        ),
      );
      debugPrint(
        '[NativeAdPool] ♻️ Reused standby → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return slot;
    }

    final adMgrController = _tryTakeFromAdManager(placement);
    if (adMgrController != null) {
      slot._emit(
        NativeSlotState(
          status: AdStatus.loaded,
          controller: adMgrController,
          loadedTime: DateTime.now(),
        ),
      );
      debugPrint(
        '[NativeAdPool] 🌉 Bridged from AdManager → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return slot;
    }

    final adMgrState = _adManager.getAdState(placement);
    if (adMgrState.status == AdStatus.loading) {
      slot._emit(const NativeSlotState(status: AdStatus.loading));
      _waitForAdManager(slot, placement, explicitRemoteKey: explicitRemoteKey);
      debugPrint(
        '[NativeAdPool] ⏳ Waiting for AdManager → slot ${slot.id}: '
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

  NativeAdController? _tryTakeFromAdManager(AdMobKeys placement) {
    final controller = _adManager.getNativeAdController(placement);
    if (controller == null) {
      return null;
    }

    _adManager.getController(placement).add(AdState(status: AdStatus.init));

    debugPrint(
      '[NativeAdPool] 🎯 Took controller from AdManager: ${placement.adKey}',
    );
    return controller;
  }

  void _waitForAdManager(
    NativeAdSlot slot,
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
          state.adObject is NativeAdController) {
        sub?.cancel();
        _adManagerWaitSubs.remove(slot.id);

        final controller = _tryTakeFromAdManager(placement);
        if (controller != null) {
          slot._emit(
            NativeSlotState(
              status: AdStatus.loaded,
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

  void _loadForSlot(NativeAdSlot slot, {AdRemoteKeys? explicitRemoteKey}) {
    final placement = slot.placement;

    if (!_hasInternet()) {
      debugPrint(
        '[NativeAdPool] 📴 No internet → skip load ${placement.adKey}',
      );
      slot._emit(const NativeSlotState(status: AdStatus.loadFailed));
      return;
    }

    if (!_adManager.isAdEnabled(
      placement,
      explicitRemoteKey: explicitRemoteKey,
    )) {
      debugPrint('[NativeAdPool] 🚫 Ad disabled: ${placement.adKey}');
      slot._emit(const NativeSlotState(status: AdStatus.loadFailed));
      return;
    }

    final adFloors = _adManager.getAdFloors(placement);
    if (adFloors.isEmpty) {
      debugPrint('[NativeAdPool] ⚠️ No ad floors: ${placement.adKey}');
      slot._emit(const NativeSlotState(status: AdStatus.loadFailed));
      return;
    }

    debugPrint(
      '[NativeAdPool] 📰 Loading native → slot ${slot.id}: '
      '${placement.adKey} (factory: ${slot.factoryId})',
    );

    slot._emit(const NativeSlotState(status: AdStatus.loading));

    final controller = NativeAdController(
      adFloors: adFloors,
      factoryId: slot.factoryId,
      adKey: placement.adKey,
    );

    controller
      ..onLoaded = (ad) {
        if (!_activeSlots.containsKey(slot.id)) {
          final standbyKey = _StandbyKey(placement, slot.factoryId);
          _standbyControllers.putIfAbsent(standbyKey, () => []);
          _standbyControllers[standbyKey]!.add(
            _StandbyEntry(controller, DateTime.now()),
          );
          debugPrint(
            '[NativeAdPool] ✅ Loaded but slot released → standby: '
            '${placement.adKey}',
          );
          return;
        }
        debugPrint(
          '[NativeAdPool] ✅ Loaded → slot ${slot.id}: ${placement.adKey}',
        );
        slot._emit(
          NativeSlotState(
            status: AdStatus.loaded,
            controller: controller,
            loadedTime: DateTime.now(),
          ),
        );
      }
      ..onAdFailedToLoad = (ad, error) {
        debugPrint(
          '[NativeAdPool] ❌ Load failed → slot ${slot.id}: ${error.message}',
        );
        if (_activeSlots.containsKey(slot.id)) {
          slot._emit(const NativeSlotState(status: AdStatus.loadFailed));
        }
      }
      ..onAdClicked = (ad) {
        debugPrint('[NativeAdPool] 👆 Clicked → slot ${slot.id}');
        if (_activeSlots.containsKey(slot.id)) {
          slot._emit(
            NativeSlotState(
              status: AdStatus.clicked,
              controller: controller,
              loadedTime: slot.currentState.loadedTime,
            ),
          );
        }
      }
      ..onAdImpression = (ad) {
        debugPrint('[NativeAdPool] 👁️ Impression → slot ${slot.id}');
        if (_activeSlots.containsKey(slot.id)) {
          slot._emit(
            NativeSlotState(
              status: AdStatus.impression,
              controller: controller,
              loadedTime: slot.currentState.loadedTime,
            ),
          );
        }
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
    final standbyKey = _StandbyKey(placement, slot.factoryId);

    final oldController = slot.currentState.controller;
    if (oldController != null) {
      _disposeController(oldController);
    }

    slot._emit(const NativeSlotState(status: AdStatus.init));

    _cleanExpiredStandby(standbyKey);

    final standby = _standbyControllers[standbyKey];
    if (standby != null && standby.isNotEmpty) {
      final entry = standby.removeAt(0);
      slot._emit(
        NativeSlotState(
          status: AdStatus.loaded,
          controller: entry.controller,
          loadedTime: entry.loadedTime,
        ),
      );
      debugPrint(
        '[NativeAdPool] ♻️ Reused standby on reload → slot ${slot.id}: '
        '${placement.adKey}',
      );
      return;
    }

    final adMgrController = _tryTakeFromAdManager(placement);
    if (adMgrController != null) {
      slot._emit(
        NativeSlotState(
          status: AdStatus.loaded,
          controller: adMgrController,
          loadedTime: DateTime.now(),
        ),
      );
      debugPrint(
        '[NativeAdPool] 🌉 Bridged from AdManager on reload → '
        'slot ${slot.id}: ${placement.adKey}',
      );
      return;
    }

    final adMgrState = _adManager.getAdState(placement);
    if (adMgrState.status == AdStatus.loading) {
      slot._emit(const NativeSlotState(status: AdStatus.loading));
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
      final standbyKey = _StandbyKey(slot.placement, slot.factoryId);
      _standbyControllers.putIfAbsent(standbyKey, () => []);
      _standbyControllers[standbyKey]!.add(
        _StandbyEntry(controller, state.loadedTime ?? DateTime.now()),
      );
      debugPrint(
        '[NativeAdPool] 🛡️ Preserved → standby: ${slot.placement.adKey}',
      );
    } else if (controller != null) {
      _disposeController(controller);
      debugPrint(
        '[NativeAdPool] 🧹 Disposed controller: ${slot.placement.adKey}',
      );
    }

    slot._close();
  }

  // ─────────────────────────────────────────────
  // 🔥 Pre-warm — load ahead for future routes
  // ─────────────────────────────────────────────

  void preWarm(
    AdMobKeys placement, {
    String factoryId = 'bottomMediumNative',
    int count = 1,
    AdRemoteKeys? explicitRemoteKey,
  }) {
    final standbyKey = _StandbyKey(placement, factoryId);
    final existing = _standbyControllers[standbyKey]?.length ?? 0;
    final needed = count - existing;
    if (needed <= 0) {
      return;
    }

    for (int i = 0; i < needed; i++) {
      _loadStandby(
        placement,
        factoryId: factoryId,
        explicitRemoteKey: explicitRemoteKey,
      );
    }
  }

  void _loadStandby(
    AdMobKeys placement, {
    required String factoryId,
    AdRemoteKeys? explicitRemoteKey,
  }) {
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

    debugPrint(
      '[NativeAdPool] 🔥 Pre-warming standby: ${placement.adKey} '
      '(factory: $factoryId)',
    );

    final controller = NativeAdController(
      adFloors: adFloors,
      factoryId: factoryId,
      adKey: placement.adKey,
    );

    final standbyKey = _StandbyKey(placement, factoryId);

    controller
      ..onLoaded = (ad) {
        _standbyControllers.putIfAbsent(standbyKey, () => []);
        _standbyControllers[standbyKey]!.add(
          _StandbyEntry(controller, DateTime.now()),
        );
        debugPrint('[NativeAdPool] ✅ Standby loaded: ${placement.adKey}');
      }
      ..onAdFailedToLoad = (ad, error) {
        debugPrint('[NativeAdPool] ❌ Standby load failed: ${error.message}');
      };

    controller.load();
  }

  // ─────────────────────────────────────────────
  // 🧹 Cleanup helpers
  // ─────────────────────────────────────────────

  void _cleanExpiredStandby(_StandbyKey key) {
    final standby = _standbyControllers[key];
    if (standby == null || standby.isEmpty) {
      return;
    }

    standby.removeWhere((entry) {
      if (entry.isExpired) {
        _disposeController(entry.controller);
        debugPrint(
          '[NativeAdPool] 🧹 Cleaned expired standby: ${key.placement.adKey}',
        );
        return true;
      }
      return false;
    });
  }

  /// Null callbacks + dispose (avoid ghost callbacks after dispose).
  void _disposeController(NativeAdController controller) {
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
