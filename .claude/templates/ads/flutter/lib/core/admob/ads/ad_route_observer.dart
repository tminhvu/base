// lib/core/admob/ads/ad_route_observer.dart
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import '../utils/logger_screen_event.dart';
import 'ad_coordinator.dart';

/// auto_route observer that drives predictive ad loading + screen logging.
///
/// Uses plain route NAMES (route.settings.name) — register predictions on
/// the coordinator via `registerPushPrediction` / `registerPopPrediction`
/// (the original business ScreenID mapping was removed for the template).
class AdNavigationObserver extends AutoRouterObserver {
  AdNavigationObserver(this.coordinator);
  final AdCoordinator coordinator;

  @override
  void didPush(Route route, Route? previousRoute) {
    super.didPush(route, previousRoute);
    // Page routes only — ignore dialogs, bottom sheets, popups.
    if (route is! PageRoute) return;

    final routeName = route.settings.name;
    LoggerScreenEvent.instance.sendLog(routeName ?? '');
    coordinator.triggerPushPrediction(routeName);
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    super.didPop(route, previousRoute);
    // Page routes only — ignore dialogs, bottom sheets, popups.
    if (route is! PageRoute) return;

    // previousRoute is the screen the user is going BACK to.
    final routeName = previousRoute?.settings.name;
    LoggerScreenEvent.instance.sendLog(routeName ?? '');
    coordinator.triggerPopPrediction(routeName);
  }
}
