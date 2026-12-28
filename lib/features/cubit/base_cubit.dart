// lib/features/cubit/base_cubit.dart
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/exceptions/failure.dart';
import '../../core/exceptions/failure_logger.dart';
import '../../core/exceptions/failure_text.dart';
import '../../core/shared/utils/localization_helper.dart';
import 'base_state.dart';

/// Base class every feature cubit should extend.
///
/// Provides convenience helpers for the universal `isLoading` / `error` /
/// `cubitStatus` slots in [BaseState].
///
/// Note on semantics: [BaseState.copyWith] follows "preserve on omit"
/// — every helper below passes the fields it wants to change EXPLICITLY,
/// and the ones it omits stay as-is. Notably [clearError] passes
/// `error: null` explicitly; that only clears (rather than being a
/// no-op via preserve) because the base uses a sentinel default. See
/// [BaseState]'s docstring for the full pattern + history.
///
/// Usage (repositories return `Result<T>` — switch on it, never try/catch
/// across the layer boundary):
/// ```dart
/// class ProfileCubit extends BaseCubit<ProfileState> {
///   ProfileCubit(this._repo) : super(const ProfileState());
///   final ProfileRepository _repo;
///
///   Future<void> load() async {
///     emit(state.copyWith(isLoading: true, error: null) as ProfileState);
///     final result = await _repo.fetchProfile();
///     switch (result) {
///       case Ok(:final value):
///         emit(state.copyWith(isLoading: false, profile: value));
///       case Err(:final failure):
///         showFailure(failure);
///     }
///   }
/// }
/// ```
abstract class BaseCubit<T extends BaseState> extends Cubit<T> {
  BaseCubit(super.initialState);

  /// The one way a cubit ends a failed attempt: reports the failure, stops
  /// loading and shows the user the localized text for its kind (see
  /// `failureText`). A cancelled request shows nothing.
  void showFailure(Failure failure) {
    logFailure(failure);
    final text = failureText(failure, L10n.tr);
    if (text == null) {
      hideLoading();
    } else {
      showError(text);
    }
  }

  bool _running = false;

  /// Runs [action] unless one started through here is still running, so a
  /// second tap while the first request is out does nothing.
  ///
  /// With a [limit], an action that takes longer ends as a failure the user
  /// can retry (the action itself is not stopped; a network call has Dio's
  /// own timeouts). Nothing waits without a limit: pass one for work that
  /// has no timeout of its own.
  Future<void> runExclusive(
    Future<void> Function() action, {
    Duration? limit,
  }) async {
    if (_running) return;
    _running = true;
    try {
      if (limit == null) {
        await action();
      } else {
        await action().timeout(limit);
      }
    } on TimeoutException {
      if (!isClosed) {
        showFailure(
          const NetworkFailure('Action timed out', errorCode: 'timeout'),
        );
      }
    } finally {
      _running = false;
    }
  }

  /// Sets `isLoading`, leaving the error as it is.
  void showLoading() {
    emit(state.copyWith(isLoading: true) as T);
  }

  void hideLoading() {
    emit(state.copyWith(isLoading: false) as T);
  }

  /// Set an error AND flip loading off. For a [Failure], call [showFailure]
  /// instead: this takes text that is already written for the user. Passes
  /// both explicitly because preserve-
  /// on-omit means a bare `copyWith(error: ...)` would leave loading
  /// stuck at whatever it was.
  void showError(String error) {
    emit(state.copyWith(error: error, isLoading: false) as T);
  }

  /// Explicit `error: null` → cleared. Works because [BaseState.copyWith]
  /// distinguishes "omit" (preserve) from "explicit null" (clear) via
  /// its sentinel default. Do not "simplify" by dropping the `null`.
  void clearError() {
    emit(state.copyWith(error: null) as T);
  }

  /// Emits a one-shot UI signal (navigate by default). The view acts on it
  /// and then calls [hideCubitStatus].
  void showCubitStatus({CubitStatus status = CubitStatus.navigator}) {
    emit(state.copyWith(cubitStatus: status) as T);
  }

  void hideCubitStatus() {
    emit(state.copyWith(cubitStatus: CubitStatus.none) as T);
  }
}
