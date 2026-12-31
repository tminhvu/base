import 'package:base_app/core/shared/utils/hidden_navigation_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  const given = MediaQueryData(
    padding: EdgeInsets.only(top: 24, bottom: 48),
    viewPadding: EdgeInsets.only(top: 24, bottom: 48),
    viewInsets: EdgeInsets.only(bottom: 300),
  );

  test('Android’s hidden bar takes no room, the keyboard and notch do', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final data = withoutHiddenNavigationBar(given);
    expect(data.padding, const EdgeInsets.only(top: 24));
    expect(data.viewPadding, const EdgeInsets.only(top: 24));
    expect(data.viewInsets, given.viewInsets);
  });

  test('the iPhone’s home indicator keeps its room', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(withoutHiddenNavigationBar(given), given);
  });
}
