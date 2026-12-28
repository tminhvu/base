// lib/core/admob/ads/ad_models.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_models.dart — Models for the ads system                  ║
// ╚══════════════════════════════════════════════════════════════╝

import 'ad_enums.dart';

/// State of a single ad placement, emitted via a BehaviorSubject.
class AdState {
  AdState({required this.status, this.adObject, this.lastLoadedTime});
  final AdStatus status;
  final dynamic adObject;
  final DateTime? lastLoadedTime;

  /// An ad expires 4 hours after load (per Google's policy).
  bool get isExpired =>
      lastLoadedTime != null &&
      DateTime.now().difference(lastLoadedTime!).inHours >= 4;

  @override
  String toString() => 'AdState(status: $status)';
}

/// Info about an overlay currently active on screen.
class ActiveOverlay {
  ActiveOverlay({required this.type, this.name}) : startTime = DateTime.now();
  final OverlayType type;
  final String? name;
  final DateTime startTime;
}
