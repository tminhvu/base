// lib/core/exceptions/failure.dart

import 'package:equatable/equatable.dart';

/// What the user can do about a failure. The UI switches on this (through
/// `failureText`), never on a data-layer detail such as an HTTP status.
///
/// Closed on purpose: a new source of failures maps into these in its
/// [Failure] subtype; a message one screen needs gets its own subtype with
/// the fitting kind, not a new kind.
enum FailureKind {
  /// The network is down or too slow.
  checkConnection,

  /// The service refused or broke; the same request can work later.
  tryLater,

  /// The session is over.
  signInAgain,

  /// The request itself was wrong; repeating it unchanged cannot work.
  changeInput,

  /// This build is too old for the service.
  updateApp,

  /// Something failed on the phone; doing it again can work.
  retry,

  /// Nothing to show (the user cancelled).
  none,
}

/// Base type for domain-level failures. Use these as the error channel of a
/// [Result] return value instead of throwing across layer boundaries.
///
/// Pure Dart on purpose: the domain layer imports this and must not pull in
/// Flutter or a Firebase plugin. Crashlytics reporting lives in
/// `failure_logger.dart`.
abstract class Failure extends Equatable {
  const Failure(this.message, {this.errorCode, this.stackTrace});

  /// Detail for logs and crash reports — often English text from the data
  /// layer. NOT for the user: screens show `failureText(failure, l10n)`.
  final String message;

  /// What the user can do about it.
  FailureKind get kind;

  /// Short machine-readable slug (`unauthorized`, `parseError`,
  /// `cancelled`…) for code to branch on.
  final String? errorCode;

  /// Where the underlying error was caught, for crash reports. Not part of
  /// equality.
  final StackTrace? stackTrace;

  @override
  List<Object?> get props => [message, errorCode];

  /// Equatable only stringifies props in DEBUG, so a release-build
  /// Crashlytics report would otherwise read as the bare type name
  /// (`ServerFailure`) with no message. [stackTrace] is deliberately left
  /// out — Crashlytics takes it as its own argument.
  @override
  String toString() =>
      '$runtimeType($message${errorCode == null ? '' : ', code: $errorCode'})';
}

/// Input rejected before hitting any backend (form / argument validation).
/// Its [message] is the one exception to "not for the user": the app writes
/// it for the user, already localized, and `failureText` shows it as it is.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.errorCode});

  @override
  FailureKind get kind => FailureKind.changeInput;
}

/// The server answered with an error (4xx / 5xx), or its error body.
class ServerFailure extends Failure {
  const ServerFailure(
    super.message, {
    this.statusCode,
    super.errorCode,
    super.stackTrace,
  });

  /// HTTP status of the response, when there was one.
  final int? statusCode;

  /// The status stays here, in the data layer's failure; only the kind goes
  /// up to the UI.
  @override
  FailureKind get kind => switch (statusCode) {
    400 || 422 => FailureKind.changeInput,
    426 => FailureKind.updateApp,
    _ => FailureKind.tryLater,
  };

  @override
  List<Object?> get props => [...super.props, statusCode];
}

/// 401 — missing / expired credentials. [errorCode] is the body's code,
/// `unauthorized` when it gave none.
class UnauthorizedFailure extends ServerFailure {
  const UnauthorizedFailure(
    super.message, {
    String? errorCode,
    super.stackTrace,
  }) : super(statusCode: 401, errorCode: errorCode ?? 'unauthorized');

  @override
  FailureKind get kind => FailureKind.signInAgain;
}

/// Transport-level: offline, DNS, connection refused, timeouts. Transient —
/// usually worth a retry and never worth a fatal crash report.
class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.errorCode, super.stackTrace});

  @override
  FailureKind get kind => FailureKind.checkConnection;
}

/// The caller cancelled the request (e.g. a `CancelToken`). Not an error for
/// the user — cubits should silently drop it.
class CancelledFailure extends Failure {
  const CancelledFailure([super.message = 'Cancelled'])
    : super(errorCode: 'cancelled');

  @override
  FailureKind get kind => FailureKind.none;
}

/// A response (or stored payload) didn't match the expected shape.
class ParseFailure extends Failure {
  const ParseFailure(super.message, {super.stackTrace})
    : super(errorCode: 'parseError');

  /// The user cannot fix a response the app cannot read; a server fix can.
  @override
  FailureKind get kind => FailureKind.tryLater;
}

/// Local storage (drift / prefs / secure storage) read or write failed.
class CacheFailure extends Failure {
  const CacheFailure(super.message, {super.errorCode, super.stackTrace});

  @override
  FailureKind get kind => FailureKind.retry;
}

/// Anything not classified above.
class UnknownFailure extends Failure {
  const UnknownFailure(super.message, {super.stackTrace})
    : super(errorCode: 'unknown');

  @override
  FailureKind get kind => FailureKind.retry;
}
