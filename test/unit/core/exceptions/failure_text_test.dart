import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/failure_text.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  test('each failure maps to what the user can do about it', () {
    expect(const NetworkFailure('x').kind, FailureKind.checkConnection);
    expect(const UnauthorizedFailure('x').kind, FailureKind.signInAgain);
    expect(const CancelledFailure().kind, FailureKind.none);
    expect(const ParseFailure('x').kind, FailureKind.tryLater);
    expect(const CacheFailure('x').kind, FailureKind.retry);
    expect(const UnknownFailure('x').kind, FailureKind.retry);
    expect(const ValidationFailure('x').kind, FailureKind.changeInput);
  });

  test('a server failure takes its kind from the status', () {
    FailureKind kindOf(int? status) =>
        ServerFailure('x', statusCode: status).kind;

    expect(kindOf(400), FailureKind.changeInput);
    expect(kindOf(422), FailureKind.changeInput);
    expect(kindOf(426), FailureKind.updateApp);
    expect(kindOf(404), FailureKind.tryLater);
    expect(kindOf(500), FailureKind.tryLater);
    expect(kindOf(null), FailureKind.tryLater);
  });

  test('the user text comes from the kind, not from the log message', () {
    expect(
      failureText(const NetworkFailure('SocketException: errno 7'), en),
      en.error_check_connection,
    );
    expect(
      failureText(const ServerFailure('Internal server error'), en),
      en.error_try_later,
    );
    expect(
      failureText(const UnauthorizedFailure('Token expired'), en),
      en.error_sign_in_again,
    );
    expect(
      failureText(const ServerFailure('bad', statusCode: 422), en),
      en.error_change_input,
    );
    expect(
      failureText(const ServerFailure('old', statusCode: 426), en),
      en.error_update_app,
    );
    expect(failureText(const UnknownFailure('boom'), en), en.error_generic);
  });

  test('a cancelled request has no text', () {
    expect(failureText(const CancelledFailure(), en), isNull);
  });

  test('a validation message is shown as the app wrote it', () {
    expect(
      failureText(const ValidationFailure('Name is too short'), en),
      'Name is too short',
    );
  });

  test('the text follows the language', () {
    final vi = lookupAppLocalizations(const Locale('vi'));

    expect(
      failureText(const NetworkFailure('x'), vi),
      vi.error_check_connection,
    );
    expect(vi.error_check_connection, isNot(en.error_check_connection));
  });
}
