// lib/app/observer/bloc_observer.dart
// ignore_for_file: avoid_print
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/shared/utils/crash_reporter.dart';
import '../../features/cubit/base_state.dart';

/// Opt-out marker for high-frequency Cubits/Blocs whose state changes
/// would flood the debug console via [AppBlocObserver.onChange].
///
/// Apply as a mixin on the cubit class (e.g. a cubit that emits on every
/// sensor frame). Only [AppBlocObserver.onChange] is silenced — create /
/// close / error still log so lifecycle and crashes stay visible.
///
/// ```dart
/// class CompassCubit extends BaseCubit<CompassState> with QuietBloc { ... }
/// ```
///
/// Override [logsChange] to keep the changes that matter — e.g. everything
/// but a ticking clock.
mixin QuietBloc {
  /// Whether [change] gets a log line. None, unless overridden.
  bool logsChange(Change<dynamic> change) => false;
}

/// How [AppBlocObserver] prints a state change.
enum BlocLogStyle {
  /// The whole `Change` — both states, every field.
  full,

  /// One short line: the state's [BaseState.logLabel], if it has one, then
  /// only the fields that changed, old → new.
  summary,
}

/// Global Bloc/Cubit observer — debug lifecycle logging + Crashlytics
/// bridge for uncaught cubit/bloc errors.
///
/// Wired in `AppConfig.init()`, where [style] is picked.
///
/// [onError] forwards every uncaught bloc/cubit error to Crashlytics with
/// `fatal` decided by [isRecoverableError] (transient network/IO errors →
/// non-fatal so crash-free-users stays clean). [reportZoneError] no-ops
/// safely when Firebase isn't up.
class AppBlocObserver extends BlocObserver {
  AppBlocObserver({required this.style});

  final BlocLogStyle style;

  /// Longest a value gets in a [BlocLogStyle.summary] line.
  static const int _maxValueLength = 80;

  @override
  void onCreate(BlocBase<dynamic> bloc) {
    super.onCreate(bloc);
    if (kDebugMode) {
      print('Bloc Log: ${bloc.runtimeType} created');
    }
  }

  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    if (!kDebugMode) return;
    if (bloc is QuietBloc && !(bloc as QuietBloc).logsChange(change)) return;
    print(switch (style) {
      BlocLogStyle.full => 'Bloc Log: ${bloc.runtimeType} --> $change',
      BlocLogStyle.summary =>
        'Bloc Log: ${bloc.runtimeType} ${_summary(change)}',
    });
  }

  /// `[label] old → new · old → new`, the changed fields in the state's
  /// `props` order (Equatable has no field names to give).
  static String _summary(Change<dynamic> change) {
    final previous = change.currentState;
    final next = change.nextState;
    final label = next is BaseState ? next.logLabel : null;
    final changes = _changedFields(previous, next);
    return [
      if (label != null) '[$label]',
      if (changes.isEmpty) '(no field changed)' else changes.join(' · '),
    ].join(' ');
  }

  static List<String> _changedFields(Object? previous, Object? next) {
    if (previous is! Equatable ||
        next is! Equatable ||
        previous.runtimeType != next.runtimeType ||
        previous.props.length != next.props.length) {
      return ['${_short(previous)} → ${_short(next)}'];
    }
    return [
      for (var i = 0; i < next.props.length; i++)
        // Compared as Equatable does, so lists and sets compare by content.
        if (_Value(previous.props[i]) != _Value(next.props[i]))
          '${_short(previous.props[i])} → ${_short(next.props[i])}',
    ];
  }

  static String _short(Object? value) {
    final text = value.toString();
    return text.length <= _maxValueLength
        ? text
        : '${text.substring(0, _maxValueLength)}…';
  }

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    if (kDebugMode) {
      print('Bloc Log: onError(${bloc.runtimeType}, $error, $stackTrace)');
    }
    reportZoneError(
      error,
      stackTrace,
      reason: 'BlocObserver uncaught: ${bloc.runtimeType}',
    );
    super.onError(bloc, error, stackTrace);
  }

  @override
  void onClose(BlocBase<dynamic> bloc) {
    super.onClose(bloc);
    if (kDebugMode) {
      print('Bloc Log: ${bloc.runtimeType} closed');
    }
  }
}

/// One value, compared by content the way Equatable compares its props.
class _Value extends Equatable {
  const _Value(this.value);

  final Object? value;

  @override
  List<Object?> get props => [value];
}
