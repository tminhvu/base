// lib/core/shared/extension/string_utils_extension.dart

extension StringUtilsExtension on String? {
  /// True when the string is non-null and non-empty.
  bool get isValid {
    final value = this;
    return value != null && value.isNotEmpty;
  }
}
