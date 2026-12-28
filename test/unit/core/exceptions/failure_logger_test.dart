import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/failure_logger.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/captured_logs.dart';

void main() {
  test('a cancelled request is not logged', () async {
    final logs = await captureLogs(() => logFailure(const CancelledFailure()));

    expect(logs, isEmpty);
  });

  test('a network failure is logged', () async {
    final logs = await captureLogs(
      () => logFailure(const NetworkFailure('offline')),
    );

    expect(logs.single, contains('NetworkFailure(offline)'));
  });

  test('a server failure is logged, with Firebase not started', () async {
    final logs = await captureLogs(
      () => logFailure(const ServerFailure('boom', statusCode: 500)),
    );

    expect(logs.single, contains('ServerFailure(boom)'));
  });

  test('a failure prints its message and code in release form', () {
    expect(
      const UnauthorizedFailure('Token expired').toString(),
      'UnauthorizedFailure(Token expired, code: unauthorized)',
    );
    expect(
      const NetworkFailure('offline').toString(),
      'NetworkFailure(offline)',
    );
  });

  test('a background isolate error is logged as an unknown failure', () async {
    final logs = await captureLogs(
      () => reportBackgroundIsolateError(
        'FCM background handler',
        StateError('boom'),
        StackTrace.current,
      ),
    );

    expect(
      logs.single,
      contains('background isolate (FCM background handler)'),
    );
  });
}
