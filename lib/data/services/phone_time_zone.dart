// lib/data/services/phone_time_zone.dart
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../core/shared/utils/logger_helper.dart';

/// Loads the time zone database and makes the phone's own zone `tz.local`.
///
/// Some phones give a name the database does not have (a custom system, a
/// zone added since), or none at all. `tz.local` stays UTC then: a
/// notification scheduled for a moment still comes at that moment, and only
/// one repeated at an hour of the day is off by the difference.
Future<void> loadPhoneTimeZone({
  Future<String> Function() readName = _nameOfPhone,
}) async {
  tz.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation(await readName()));
  } on Object catch (error, stackTrace) {
    logger.w(
      "[Notif] the phone's time zone is not known; scheduling in UTC",
      error: error,
      stackTrace: stackTrace,
    );
  }
}

Future<String> _nameOfPhone() async =>
    (await FlutterTimezone.getLocalTimezone()).identifier;
