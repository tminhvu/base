import 'package:base_app/domain/time/offset_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parse', () {
    test('keeps the moment and the offset it was written with', () {
      final time = OffsetTime.parse('2026-12-30T21:04:00+07:00');

      expect(time.instant, DateTime.utc(2026, 12, 30, 14, 4));
      expect(time.offset, const Duration(hours: 7));
    });

    test('reads an offset behind UTC, and one with minutes', () {
      expect(
        OffsetTime.parse('2026-12-30T21:04:00-03:30').offset,
        -const Duration(hours: 3, minutes: 30),
      );
      expect(
        OffsetTime.parse('2026-12-30T21:04:00-03:30').instant,
        DateTime.utc(2026, 12, 31, 0, 34),
      );
    });

    test('refuses a time without an offset, whose day would be a guess', () {
      expect(
        () => OffsetTime.parse('2026-12-30T21:04:00Z'),
        throwsFormatException,
      );
      expect(
        () => OffsetTime.parse('2026-12-30T21:04:00'),
        throwsFormatException,
      );
      expect(() => OffsetTime.parse('soon'), throwsFormatException);
    });
  });

  group('day', () {
    test('is the day as written, not the day it was in UTC', () {
      expect(
        OffsetTime.parse('2026-12-31T00:30:00+07:00').day,
        DateTime(2026, 12, 31),
      );
      expect(
        OffsetTime.parse('2026-12-30T23:30:00-08:00').day,
        DateTime(2026, 12, 30),
      );
    });
  });

  group('toString', () {
    test('gives back the text it was read from', () {
      for (final text in [
        '2026-12-30T21:04:00+07:00',
        '2026-12-30T00:00:00-03:30',
        '2026-01-01T00:00:00+00:00',
        '2026-12-30T21:04:00.250+05:45',
      ]) {
        expect('${OffsetTime.parse(text)}', text);
      }
    });
  });

  group('compared', () {
    final hanoi = OffsetTime.parse('2026-12-08T14:30:00+07:00');
    final california = OffsetTime.parse('2026-12-07T23:30:00-08:00');
    final later = OffsetTime.parse('2026-12-07T23:31:30-08:00');

    test('the moment counts, not what the clocks showed', () {
      expect(hanoi.compareTo(california), 0);
      expect(hanoi.compareTo(later), isNegative);
      expect(hanoi.isBefore(later), isTrue);
      expect(later.isBefore(hanoi), isFalse);
      expect(later.difference(hanoi), const Duration(minutes: 1, seconds: 30));
    });

    test('one moment on two clocks is still two times', () {
      expect(hanoi, isNot(california));
    });
  });

  test('clock is what the user saw then, on any phone', () {
    expect(
      OffsetTime.parse('2026-12-07T23:30:59-08:00').clock,
      DateTime(2026, 12, 7, 23, 30),
    );
  });

  test("of takes the phone's own clock", () {
    final moment = DateTime(2026, 12, 30, 21, 4);
    final time = OffsetTime.of(moment);

    expect(time.instant, moment.toUtc());
    expect(time.offset, moment.timeZoneOffset);
    expect(time.day, DateTime(2026, 12, 30));
    expect(OffsetTime.parse('$time'), time);
  });
}
