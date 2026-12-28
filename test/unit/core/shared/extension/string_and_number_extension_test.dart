import 'package:base_app/core/shared/extension/number_utils_extension.dart';
import 'package:base_app/core/shared/extension/string_utils_extension.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isValid is true only for a string with text', () {
    const String? none = null;

    expect('a'.isValid, isTrue);
    expect(' '.isValid, isTrue);
    expect(''.isValid, isFalse);
    expect(none.isValid, isFalse);
  });

  test('toInt reads whole numbers only', () {
    const String? none = null;

    expect('42'.toInt(), 42);
    expect('-7'.toInt(), -7);
    expect('1.5'.toInt(), isNull);
    expect('abc'.toInt(), isNull);
    expect(''.toInt(), isNull);
    expect(none.toInt(), isNull);
  });

  test('toIntOrZero gives 0 for what is not a whole number', () {
    const String? none = null;

    expect('42'.toIntOrZero(), 42);
    expect('1.5'.toIntOrZero(), 0);
    expect(none.toIntOrZero(), 0);
  });

  test('toDouble reads numbers with or without a fraction', () {
    const String? none = null;

    expect('1.5'.toDouble(), 1.5);
    expect('2'.toDouble(), 2.0);
    expect('1,5'.toDouble(), isNull);
    expect(none.toDouble(), isNull);
  });

  test('toDoubleOrZero gives 0 for what is not a number', () {
    const String? none = null;

    expect('1.5'.toDoubleOrZero(), 1.5);
    expect('abc'.toDoubleOrZero(), 0);
    expect(none.toDoubleOrZero(), 0);
  });
}
