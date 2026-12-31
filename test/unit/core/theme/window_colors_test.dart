// Android draws what is behind the app before the app can, from its own
// resources, so the color is written twice.
import 'dart:io';

import 'package:base_app/core/theme/app_colors.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Color windowColorIn(String folder) {
    final xml = File(
      'android/app/src/main/res/$folder/colors.xml',
    ).readAsStringSync();
    final hex = RegExp(
      '<color name="window_background">#([0-9A-Fa-f]{6})</color>',
    ).firstMatch(xml)!.group(1)!;
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }

  test('the window behind the app has the app’s own ground', () {
    expect(windowColorIn('values'), AppColors.light.background);
    expect(windowColorIn('values-night'), AppColors.dark.background);
  });
}
