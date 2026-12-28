// lib/core/shared/utils/timestamp_helper.dart
//
// Generic helpers for ISO-8601 UTC timestamp strings (e.g. `createdAt` /
// `updatedAt` audit fields). Self-contained — depends only on
// `dart:core` (DateTime), no intl / no business logic.

/// Static utilities for producing and parsing canonical timestamp strings.
class TimestampHelper {
  TimestampHelper._();

  /// Current time as a canonical UTC ISO-8601 string.
  static String now() => DateTime.now().toUtc().toIso8601String();

  /// Parses [value] into a [DateTime], or `null` if it is not parseable.
  /// The result is always normalized to local time for display.
  static DateTime? parse(String? value) {
    if (value == null || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    return parsed?.toLocal();
  }

  /// Formats [dateTime] as a canonical UTC ISO-8601 string.
  static String format(DateTime dateTime) => dateTime.toUtc().toIso8601String();

  /// Whether [value] is a non-empty, parseable timestamp string.
  static bool isValid(String? value) => parse(value) != null;

  static String _two(int n) => n.toString().padLeft(2, '0');
}

/// Display helpers for raw timestamp strings coming out of the database.
extension TimestampDisplayExtension on String? {
  /// `YYYY-MM-DD HH:MM` (local time), or an empty string if invalid.
  String toDisplayString() {
    final dt = TimestampHelper.parse(this);
    if (dt == null) return '';
    final d =
        '${dt.year}-'
        '${TimestampHelper._two(dt.month)}-'
        '${TimestampHelper._two(dt.day)}';
    final t =
        '${TimestampHelper._two(dt.hour)}:'
        '${TimestampHelper._two(dt.minute)}';
    return '$d $t';
  }

  /// Coarse relative description: `just now`, `5m ago`, `3h ago`,
  /// `2d ago`, or the short date for anything older than a week.
  String toRelativeTime() {
    final dt = TimestampHelper.parse(this);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.isNegative) return 'just now';
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return toShortDisplay();
  }

  /// `YYYY-MM-DD` (local time), or an empty string if invalid.
  String toShortDisplay() {
    final dt = TimestampHelper.parse(this);
    if (dt == null) return '';
    return '${dt.year}-'
        '${TimestampHelper._two(dt.month)}-'
        '${TimestampHelper._two(dt.day)}';
  }
}
