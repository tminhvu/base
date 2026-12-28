// lib/core/admob/ads/overlay_manager.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  overlay_manager.dart — Tracks on-screen overlays            ║
// ╚══════════════════════════════════════════════════════════════╝

import 'package:rxdart/rxdart.dart';

import 'ad_enums.dart';
import 'ad_models.dart';

/// Tracks overlays (Dialog, BottomSheet, SnackBar, ...) shown on screen.
///
/// When any overlay is active → `isScreenClean = false` → ads are hidden
/// so the user can't accidentally tap an ad behind the overlay.
class OverlayManager {
  final _activeOverlaysSubject =
      BehaviorSubject<Map<OverlayType, ActiveOverlay>>.seeded({});

  /// Stream of whether the screen is "clean" (no active overlays).
  Stream<bool> get isScreenClean =>
      _activeOverlaysSubject.stream.map((map) => map.isEmpty).distinct();

  /// Synchronous "is the screen clean right now" value.
  bool get isCurrentlyClean => _activeOverlaysSubject.value.isEmpty;

  /// Currently active overlay types.
  List<OverlayType> get currentActiveOverlays =>
      _activeOverlaysSubject.value.keys.toList();

  /// Whether a specific overlay type is currently active.
  bool isOverlayActive(OverlayType type) =>
      _activeOverlaysSubject.value.containsKey(type);

  void addOverlay(OverlayType type, {String? name}) {
    final current = Map<OverlayType, ActiveOverlay>.from(
      _activeOverlaysSubject.value,
    );
    current[type] = ActiveOverlay(type: type, name: name);
    _activeOverlaysSubject.add(current);
  }

  void removeOverlay(OverlayType type) {
    final current = Map<OverlayType, ActiveOverlay>.from(
      _activeOverlaysSubject.value,
    );
    if (current.containsKey(type)) {
      current.remove(type);
      _activeOverlaysSubject.add(current);
    }
  }

  void dispose() {
    _activeOverlaysSubject.close();
  }
}
