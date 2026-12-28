// lib/core/exceptions/result.dart

import 'package:equatable/equatable.dart';

import 'failure.dart';

/// Explicit success/failure channel for every fallible operation crossing a
/// layer boundary (repositories, data sources, services).
///
/// Sealed so `switch` is exhaustive — the analyzer rejects an unhandled
/// branch (`exhaustive_cases` + `no_default_cases` are enabled).
///
/// ```dart
/// final result = await _repo.fetchProfile();
/// switch (result) {
///   case Ok(:final value):
///     emit(state.copyWith(isLoading: false, profile: value));
///   case Err(:final failure):
///     showFailure(failure);
/// }
/// ```
sealed class Result<T> extends Equatable {
  const Result();

  bool get isOk => this is Ok<T>;

  bool get isErr => this is Err<T>;

  /// The value of an [Ok], null for an [Err]. An `Ok(null)` reads the same
  /// as an error here — `switch` on the result when that matters.
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>() => null,
  };

  /// The failure of an [Err], null for an [Ok].
  Failure? get failureOrNull => switch (this) {
    Ok<T>() => null,
    Err<T>(:final failure) => failure,
  };

  /// Transforms the success value, passing a failure through untouched.
  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Ok<T>(:final value) => Ok(transform(value)),
    Err<T>(:final failure) => Err(failure),
  };

  /// Collapses both branches into one value.
  R fold<R>(R Function(T value) onOk, R Function(Failure failure) onErr) =>
      switch (this) {
        Ok<T>(:final value) => onOk(value),
        Err<T>(:final failure) => onErr(failure),
      };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class Err<T> extends Result<T> {
  const Err(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
