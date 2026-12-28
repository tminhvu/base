import 'package:base_app/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lerp goes from this look to the other for every token', () {
    expect(
      AppColors.light.lerp(AppColors.dark, 0).values,
      AppColors.light.values,
    );
    expect(
      AppColors.light.lerp(AppColors.dark, 1).values,
      AppColors.dark.values,
    );
  });

  test('the light and the dark look differ in every token', () {
    final light = AppColors.light.values;
    final dark = AppColors.dark.values;

    for (var i = 0; i < light.length; i++) {
      expect(light[i], isNot(dark[i]), reason: 'token $i');
    }
  });

  test('lerp without another look keeps this one', () {
    expect(AppColors.light.lerp(null, 0.5).values, AppColors.light.values);
  });

  test('copyWith changes only the token it names', () {
    final changed = AppColors.light.copyWith(error: AppColors.dark.error);

    expect(changed.error, AppColors.dark.error);
    expect(changed.text, AppColors.light.text);
    expect(changed.background, AppColors.light.background);
  });
}
