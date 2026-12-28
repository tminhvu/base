// lib/core/shared/utils/date_time_helper.dart
//
// Generic date/time parse + format helper with relative day labels
// (today / yesterday / tomorrow). Self-contained — depends only on
// `dart:core` (DateTime). No intl, no business logic.
//
// Replace the English `today` / `yesterday` / `tomorrow` literals with your
// l10n strings if you need localized output.

class DateTimeHelper {
  DateTimeHelper._();

  /// Parses [value] (ISO-8601 or any [DateTime.tryParse]-able string) into a
  /// local [DateTime], or `null` if it cannot be parsed.
  static DateTime? parse(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  /// `YYYY-MM-DD`.
  static String formatDate(DateTime dt) =>
      '${dt.year}-${_two(dt.month)}-${_two(dt.day)}';

  /// `HH:MM` (24h).
  static String formatTime(DateTime dt) =>
      '${_two(dt.hour)}:${_two(dt.minute)}';

  /// `YYYY-MM-DD HH:MM`.
  static String formatDateTime(DateTime dt) =>
      '${formatDate(dt)} ${formatTime(dt)}';

  /// Whether two [DateTime]s fall on the same calendar day.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// A relative day label for [dt] relative to [now] (defaults to
  /// `DateTime.now()`): `today`, `yesterday`, `tomorrow`, or `YYYY-MM-DD`.
  static String relativeDay(DateTime dt, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final target = DateTime(dt.year, dt.month, dt.day);
    final today = DateTime(reference.year, reference.month, reference.day);
    final diffDays = target.difference(today).inDays;
    return switch (diffDays) {
      0 => 'today',
      -1 => 'yesterday',
      1 => 'tomorrow',
      _ => formatDate(dt),
    };
  }

  /// Combines [relativeDay] with the time, e.g. `today 14:05`.
  static String relativeDateTime(DateTime dt, {DateTime? now}) =>
      '${relativeDay(dt, now: now)} ${formatTime(dt)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
