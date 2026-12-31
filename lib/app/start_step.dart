// lib/app/start_step.dart

import 'dart:async';

import '../core/shared/utils/crash_reporter.dart';
import '../core/shared/utils/logger_helper.dart';

/// How long the first frame waits for one step of the start.
const Duration startStepLimit = Duration(seconds: 5);

/// Waits for [work], the step of the start called [name], but no longer than
/// [startStepLimit]: a phone whose own service never answers would keep the
/// splash up for good. The step goes on by itself after that, and its lateness
/// is reported.
Future<void> startStep(
  String name,
  Future<void> work, {
  void Function(Object error, StackTrace stackTrace, {String? reason}) report =
      reportNonFatal,
}) => work.timeout(
  startStepLimit,
  onTimeout: () {
    final late = TimeoutException(
      'The start went on without it',
      startStepLimit,
    );
    logger.w('[start] $name: $late');
    report(late, StackTrace.current, reason: 'Slow start: $name');
  },
);
