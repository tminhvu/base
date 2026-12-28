import 'package:base_app/core/shared/utils/timestamp_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// A timestamp string for the moment [ago] before now.
  String stamp(Duration ago) =>
      TimestampHelper.format(DateTime.now().subtract(ago));

  test('format writes UTC, whatever zone the time is in', () {
    final local = DateTime(2026, 3, 9, 14, 5);

    expect(TimestampHelper.format(local), local.toUtc().toIso8601String());
    expect(TimestampHelper.format(local), endsWith('Z'));
  });

  test('parse gives the same moment back, as local time', () {
    final moment = DateTime.utc(2026, 3, 9, 14, 5);

    final parsed = TimestampHelper.parse(TimestampHelper.format(moment));

    expect(parsed, isNotNull);
    expect(parsed!.isUtc, isFalse);
    expect(parsed.isAtSameMomentAs(moment), isTrue);
  });

  test('parse and isValid reject what is not a timestamp', () {
    expect(TimestampHelper.parse(null), isNull);
    expect(TimestampHelper.parse(''), isNull);
    expect(TimestampHelper.parse('yesterday'), isNull);
    expect(TimestampHelper.isValid('yesterday'), isFalse);
    expect(TimestampHelper.isValid(TimestampHelper.now()), isTrue);
  });

  test('the display forms pad month, day, hour and minute', () {
    final text = TimestampHelper.format(DateTime(2026, 3, 9, 4, 5));

    expect(text.toDisplayString(), '2026-03-09 04:05');
    expect(text.toShortDisplay(), '2026-03-09');
  });

  test('the display forms are empty for what is not a timestamp', () {
    const String? none = null;

    expect(none.toDisplayString(), '');
    expect('nope'.toShortDisplay(), '');
    expect('nope'.toRelativeTime(), '');
  });

  test('relative time moves from seconds to minutes, hours and days', () {
    expect(stamp(const Duration(seconds: 5)).toRelativeTime(), 'just now');
    expect(stamp(const Duration(minutes: 5)).toRelativeTime(), '5m ago');
    expect(stamp(const Duration(hours: 3)).toRelativeTime(), '3h ago');
    expect(stamp(const Duration(days: 2)).toRelativeTime(), '2d ago');
  });

  test('relative time is the short date after a week', () {
    final old = stamp(const Duration(days: 30));

    expect(old.toRelativeTime(), old.toShortDisplay());
  });

  test('a time in the future reads as just now', () {
    final future = TimestampHelper.format(
      DateTime.now().add(const Duration(hours: 1)),
    );

    expect(future.toRelativeTime(), 'just now');
  });
}
