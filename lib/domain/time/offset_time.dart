// lib/domain/time/offset_time.dart
//
// A moment together with the clock it was read on. A `DateTime` forgets the
// offset it was written with, and with it which day it was for the user.

import 'package:equatable/equatable.dart';

class OffsetTime extends Equatable implements Comparable<OffsetTime> {
  /// [instant], in UTC, on a clock [offset] ahead of it.
  const OffsetTime(this.instant, {required this.offset});

  /// [moment] on the phone's own clock.
  OffsetTime.of(DateTime moment)
    : instant = moment.toUtc(),
      offset = moment.timeZoneOffset;

  /// Reads [text], such as `2026-12-30T21:04:00+07:00`.
  ///
  /// Throws a [FormatException] for text without an offset: its day would be
  /// a guess.
  factory OffsetTime.parse(String text) {
    final offset = _offset.firstMatch(text);
    if (offset == null) {
      throw FormatException('A time needs an offset such as +07:00', text);
    }
    final [sign, hours, minutes] = offset.groups([1, 2, 3]).nonNulls.toList();
    final size = Duration(hours: int.parse(hours), minutes: int.parse(minutes));
    return OffsetTime(DateTime.parse(text), offset: sign == '-' ? -size : size);
  }

  static final RegExp _offset = RegExp(r'([+-])(\d{2}):(\d{2})$');

  /// The moment itself, in UTC.
  final DateTime instant;

  /// How far the clock it was read on is ahead of UTC.
  final Duration offset;

  /// The calendar day on that clock, as a local midnight. It stays the same
  /// day wherever the phone is now.
  DateTime get day {
    final wall = _wall;
    return DateTime(wall.year, wall.month, wall.day);
  }

  /// What that clock showed, to be put in words. Not a moment to reckon
  /// with: [instant] is.
  DateTime get clock {
    final wall = _wall;
    return DateTime(wall.year, wall.month, wall.day, wall.hour, wall.minute);
  }

  /// How long after [other] it is; negative when it is before.
  Duration difference(OffsetTime other) => instant.difference(other.instant);

  bool isBefore(OffsetTime other) => instant.isBefore(other.instant);

  /// The earlier moment first, whatever clocks they were read on.
  @override
  int compareTo(OffsetTime other) => instant.compareTo(other.instant);

  /// What that clock showed, in the fields of a UTC date.
  DateTime get _wall => instant.add(offset);

  /// The text [OffsetTime.parse] reads.
  @override
  String toString() {
    final wall = _wall.toIso8601String().replaceFirst('Z', '');
    final time = wall.endsWith(_noFraction)
        ? wall.substring(0, wall.length - _noFraction.length)
        : wall;
    final size = offset.abs();
    final minutes = size.inMinutes.remainder(Duration.minutesPerHour);
    return '$time${offset.isNegative ? '-' : '+'}'
        '${_twoDigits(size.inHours)}:${_twoDigits(minutes)}';
  }

  static const String _noFraction = '.000';

  static String _twoDigits(int number) => '$number'.padLeft(2, '0');

  @override
  List<Object?> get props => [instant, offset];
}
