import 'package:auto_route/auto_route.dart';
import 'package:base_app/app/navigation/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  RouteType? slideOn(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    return AppRouter().routeWithSlidingTransition(page: HomeRoute.page).type;
  }

  test('a page that slides in can be swiped back on an iPhone', () {
    expect(slideOn(TargetPlatform.iOS), isA<CupertinoRouteType>());
  });

  test('on Android it has the app’s own slide', () {
    expect(slideOn(TargetPlatform.android), isA<CustomRouteType>());
  });

  test('the app opens on one page', () {
    expect(AppRouter().routes.where((route) => route.initial), hasLength(1));
  });
}
