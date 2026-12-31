// lib/app/navigation/app_router.dart
import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';

import '../../features/contract_differences/presentation/contract_differences_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/sample/presentation/sample_page.dart';
import 'page_route_animation.dart';

part 'app_router.gr.dart';

/// auto_route configuration. Regenerate after editing routes:
///   dart run build_runner build --delete-conflicting-outputs
///
/// `RootStackRouter` already exposes `navigatorKey` — used by the
/// context-free `L10n` helper (see core/shared/utils/localization_helper).
@AutoRouterConfig(replaceInRouteName: 'Page,Route')
class AppRouter extends RootStackRouter {
  @override
  RouteType get defaultRouteType => const RouteType.cupertino();

  @override
  List<AutoRoute> get routes => [
    // Placeholder home — replace with the app's real boot flow
    // (e.g. SplashRoute initial → ... → HomeRoute).
    routeWithFadeTransition(page: HomeRoute.page, initial: true),
    // For developers: where the backend differs from `api.openapi.yaml`.
    routeWithSlidingTransition(page: ContractDifferencesRoute.page),
    // EXAMPLE — the sample feature's page. Delete with the feature.
    routeWithSlidingTransition(page: SampleRoute.page),
    // EXAMPLE — add more feature routes:
    // routeWithSlidingTransition(page: SettingsRoute.page),
    // routeWithScaleFadeTransition(page: PaywallRoute.page),
  ];

  @override
  List<AutoRouteGuard> get guards => [
    // Add root route guards here.
  ];

  /// Route wrapped with a shared fade transition.
  AutoRoute routeWithFadeTransition({
    required PageInfo page,
    bool initial = false,
  }) {
    return CustomRoute<dynamic>(
      page: page,
      initial: initial,
      transitionsBuilder: PageRouteAnimation.fade,
    );
  }

  /// Route wrapped with a shared scale + fade transition.
  AutoRoute routeWithScaleFadeTransition({
    required PageInfo page,
    bool initial = false,
  }) {
    return CustomRoute<dynamic>(
      page: page,
      initial: initial,
      transitionsBuilder: PageRouteAnimation.scaleFade,
    );
  }

  /// Route wrapped with a shared pure slide transition (no fade — best perf).
  /// An iPhone gets the system's own slide, the only one that a swipe from
  /// the edge takes back.
  AutoRoute routeWithSlidingTransition({
    required PageInfo page,
    bool initial = false,
  }) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return CupertinoRoute<dynamic>(page: page, initial: initial);
    }
    return CustomRoute<dynamic>(
      page: page,
      initial: initial,
      transitionsBuilder: PageRouteAnimation.slideRight,
    );
  }
}
