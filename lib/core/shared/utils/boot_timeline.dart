// lib/core/shared/utils/boot_timeline.dart

import 'package:flutter/foundation.dart';

/// Debug-only record of how long each boot step took, so a change to the
/// boot sequence rests on numbers from a phone, not on a guess.
///
/// [mark] reads a clock and adds no await: measuring must not change the
/// path it measures. Release builds record and print nothing.
///
/// ```
/// [boot] 412 ms: firebase 250 · di 40 · notifications 95 · connectivity 12 · remoteConfig 15
/// ```
class BootTimeline {
  /// [clock] gives the milliseconds since the timeline started; tests pass
  /// their own.
  BootTimeline({int Function()? clock})
    : _clock = clock ?? _stopwatchClock(Stopwatch()..start());

  final int Function() _clock;
  final List<({String step, int ms})> _steps = [];
  int _last = 0;

  static int Function() _stopwatchClock(Stopwatch watch) =>
      () => watch.elapsedMilliseconds;

  /// Records the time since the last mark (or the start) as [step].
  void mark(String step) {
    if (!kDebugMode) return;
    final now = _clock();
    _steps.add((step: step, ms: now - _last));
    _last = now;
  }

  /// One line: the total, then each step in order.
  String get summary {
    final steps = _steps.map((s) => '${s.step} ${s.ms}').join(' · ');
    return '$_last ms: $steps';
  }

  /// Prints [summary]. Call once, when the boot sequence is over.
  void report() {
    if (!kDebugMode) return;
    debugPrint('[boot] $summary');
  }
}
