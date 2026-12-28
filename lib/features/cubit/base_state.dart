// lib/features/cubit/base_state.dart
import 'package:equatable/equatable.dart';

/// Cubit-level UI status hint. Useful when the cubit needs to signal
/// "do a one-shot navigation" or "show a snackbar" without using
/// BlocListener.listenWhen acrobatics.
enum CubitStatus { none, navigator, snackbar }

/// Sentinel type — used ONLY as the default value for [BaseState.copyWith]'s
/// `error` slot, so the resolver can distinguish "arg omitted" from
/// "arg explicitly null".
class _ErrorSentinel {
  const _ErrorSentinel();
}

/// Base state every cubit/bloc state should extend.
///
/// Provides three universal slots:
/// - [isLoading]: in-flight async work
/// - [error]: last error message (null when none)
/// - [cubitStatus]: one-shot UI signal consumed by the view
///
/// ## `copyWith` semantics (READ THIS)
///
/// Subclasses MUST implement [copyWith] following the "preserve on omit"
/// pattern below.
///
/// - `isLoading` (non-nullable bool) → `isLoading ?? this.isLoading` —
///   omit preserves, explicit true/false sets.
/// - `cubitStatus` (non-nullable enum) → `cubitStatus ?? this.cubitStatus`
///   — same as isLoading.
/// - `error` (nullable String) → sentinel pattern via [resolveError] to
///   distinguish "omit" (preserve) from "explicit null" (clear). The
///   `Object?` parameter type is intentional — `null` and the sentinel
///   both need to pass through as distinct signals.
///
/// Concrete subclass template:
/// ```dart
/// @override
/// FooState copyWith({
///   String? foo,
///   bool? isLoading,
///   Object? error = BaseState.errorSentinel,
///   CubitStatus? cubitStatus,
/// }) {
///   return FooState(
///     foo: foo ?? this.foo,
///     isLoading: isLoading ?? this.isLoading,
///     error: resolveError(error),
///     cubitStatus: cubitStatus ?? this.cubitStatus,
///   );
/// }
/// ```
///
/// Call-site cheat sheet:
/// - `copyWith(isLoading: true)` — preserves error + cubitStatus
/// - `copyWith(error: 'msg')` — preserves isLoading + cubitStatus
/// - `copyWith(error: null)` — clears error (used by [BaseCubit.clearError])
/// - `copyWith()` — no-op emit (rarely useful)
///
/// When starting a fresh async attempt (retry / new request / new
/// session), explicitly clear stale error: `copyWith(isLoading: true,
/// error: null)`. Preserve-on-omit means the previous error otherwise
/// survives. Similarly in failure catch-blocks, explicitly flip
/// `isLoading: false`.
///
/// ## Why this design (historical bug context)
///
/// The original impl used `isLoading: isLoading ?? false` + `error: error`
/// — i.e. omitted fields clobbered to their zero-value. In practice that
/// caused (1) a blank screen: an error emit reset `isLoading`, then a
/// follow-up `copyWith(isLoading: false)` wiped the error, so the page saw
/// "not loading, no error" and rendered nothing; and (2) a minimum-loading
/// floor that only worked on the success path. The sentinel below fixes it
/// at the source. Don't replace it with `Object()` — use this const class +
/// `identical()`.
abstract class BaseState extends Equatable {
  const BaseState({
    this.isLoading = false,
    this.error,
    this.cubitStatus = CubitStatus.none,
  });

  final bool isLoading;
  final String? error;
  final CubitStatus cubitStatus;

  /// Compile-time constant used as the default value for
  /// `copyWith(... error = BaseState.errorSentinel)`. Never compare with
  /// `==` — [resolveError] uses [identical] so a caller who somehow
  /// constructs another `_ErrorSentinel` won't accidentally trigger
  /// "preserve" semantics.
  static const Object errorSentinel = _ErrorSentinel();

  BaseState copyWith({
    bool? isLoading,
    Object? error = errorSentinel,
    CubitStatus? cubitStatus,
  });

  /// Resolve the `error` arg from a `copyWith` call:
  /// - `errorSentinel` (default) → preserve current [error]
  /// - `null` (explicit) → clear
  /// - `String` → set
  ///
  /// Anything else throws — call sites should never pass a non-String
  /// non-null non-sentinel value.
  String? resolveError(Object? error) {
    return identical(error, errorSentinel) ? this.error : error as String?;
  }

  /// A few words on where the state stands, opening its debug log line
  /// (`AppBlocObserver`'s summary style) so a change reads in context —
  /// e.g. a feed's page and position. None by default.
  String? get logLabel => null;

  @override
  List<Object?> get props => [isLoading, error, cubitStatus];
}
