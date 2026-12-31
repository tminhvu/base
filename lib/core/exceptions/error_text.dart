// lib/core/exceptions/error_text.dart

import 'package:drift/drift.dart'
    show CouldNotRollBackException, DriftWrappedException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;

/// What [error] says of what went wrong, without what it was about: a database
/// error repeats what was being written and a decoding error what was being
/// read, and both can be the user's own words. For all that is reported.
String errorText(Object error) => switch (error) {
  SqliteException(
    :final extendedResultCode,
    :final operation,
    :final message,
  ) =>
    'SqliteException($extendedResultCode)'
        '${operation == null ? '' : ' while $operation'}: $message',
  FormatException(:final message) => 'FormatException: $message',
  // Its message has the numbers alone.
  RangeError() => '$error',
  ArgumentError(:final name, :final message) =>
    'ArgumentError${name == null ? '' : '($name)'}: $message',
  DriftRemoteException(:final remoteCause) => errorText(remoteCause),
  DriftWrappedException(:final cause?) => errorText(cause),
  CouldNotRollBackException(:final cause) =>
    'Not rolled back after ${errorText(cause)}',
  _ => '$error',
};

/// The same for an error that comes as its own [text], as an isolate's does:
/// what it was about stands on the lines after the first.
String errorTextOf(String text) => text.split('\n').first;

/// [error] as it can leave the phone: as it is, or as its [errorText] when it
/// has more to say than that.
Object reportableError(Object error) {
  final text = errorText(error);
  return text == '$error' ? error : ReportableError(text);
}

/// Stands in for an error that would repeat what it was about.
class ReportableError implements Exception {
  const ReportableError(this.text);

  final String text;

  @override
  String toString() => text;
}
