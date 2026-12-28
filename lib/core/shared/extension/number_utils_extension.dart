// lib/core/shared/extension/number_utils_extension.dart

/// Lenient number parsing for nullable strings, e.g. loosely typed JSON or
/// Remote Config values. Never throws.
extension StringToNumX on String? {
  /// The integer this string spells, or null when it is null or isn't one
  /// (`'1.5'` included).
  int? toInt() {
    final value = this;
    return value == null ? null : int.tryParse(value);
  }

  /// [toInt], with 0 instead of null.
  int toIntOrZero() => int.tryParse(this ?? '') ?? 0;

  /// The number this string spells, or null when it is null or isn't one.
  double? toDouble() {
    final value = this;
    return value == null ? null : double.tryParse(value);
  }

  /// [toDouble], with 0 instead of null.
  double toDoubleOrZero() => double.tryParse(this ?? '') ?? 0.0;
}
