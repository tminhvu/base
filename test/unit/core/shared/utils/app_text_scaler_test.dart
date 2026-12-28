import 'package:base_app/core/shared/utils/app_text_scaler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('appTextScaler', () {
    test('follows the phone text size up to 200%', () {
      expect(appTextScaler(const TextScaler.linear(1.5)).scale(10), 15);
      expect(appTextScaler(const TextScaler.linear(2)).scale(10), 20);
    });

    test('caps anything above 200%', () {
      expect(appTextScaler(const TextScaler.linear(3.2)).scale(10), 20);
    });

    test('keeps a smaller size and the default as chosen', () {
      expect(appTextScaler(const TextScaler.linear(0.85)).scale(10), 8.5);
      expect(appTextScaler(TextScaler.noScaling).scale(10), 10);
    });
  });
}
