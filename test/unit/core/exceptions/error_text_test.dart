// What is reported of an error says what went wrong and nothing the user
// wrote.

import 'dart:convert';
import 'dart:io';

import 'package:base_app/core/exceptions/error_text.dart';
import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:drift/native.dart' show SqliteException;
import 'package:flutter_test/flutter_test.dart';

const _secret = 'my boss is so mean';

Object _thrownBy(void Function() work) {
  try {
    work();
  } on Object catch (error) {
    return error;
  }
  fail('Nothing was thrown');
}

void main() {
  final sqlite = SqliteException(
    extendedResultCode: 1555,
    message: 'UNIQUE constraint failed: entries.id',
    operation: 'executing',
    causingStatement: "INSERT INTO entries VALUES (?, '$_secret')",
    parametersToStatement: const [_secret],
  );

  final quoting = <String, (Object, String)>{
    'a database error': (
      sqlite,
      'SqliteException(1555) while executing: '
          'UNIQUE constraint failed: entries.id',
    ),
    'one behind a transaction': (
      CouldNotRollBackException(sqlite, StackTrace.empty, 'closed'),
      'Not rolled back after SqliteException(1555) while executing: '
          'UNIQUE constraint failed: entries.id',
    ),
    'a text that is no JSON': (
      _thrownBy(() => jsonDecode('{"text": $_secret}')),
      'FormatException: Unexpected character',
    ),
    'a wrong argument': (
      ArgumentError.value(_secret, 'text', 'Too long'),
      'ArgumentError(text): Too long',
    ),
  };
  quoting.forEach((name, given) {
    test('$name keeps what it was about to itself', () {
      final (error, text) = given;
      expect('$error', contains(_secret), reason: 'It would be told');
      expect(errorText(error), text);
      expect('${reportableError(error)}', text);
    });
  });

  test('an error with nothing to hide is reported as it is', () {
    for (final error in [
      const SocketException('Connection refused'),
      RangeError.range(7, 0, 3, 'index'),
      StateError('closed'),
    ]) {
      expect(reportableError(error), same(error));
      expect(errorText(error), '$error');
    }
  });

  test('an isolate’s error, which comes as text, keeps it too', () {
    for (final error in [
      sqlite,
      _thrownBy(() => jsonDecode('{"text": $_secret}')),
    ]) {
      expect(errorTextOf('$error'), isNot(contains(_secret)));
      expect(errorTextOf('$error'), startsWith('${error.runtimeType}'));
    }
  });
}
