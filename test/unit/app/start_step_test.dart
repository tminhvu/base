import 'dart:async';

import 'package:base_app/app/start_step.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final reported = <String?>[];
  setUp(reported.clear);

  Future<void> step(Future<void> work) => startStep(
    'notifications',
    work,
    report: (error, _, {reason}) => reported.add(reason),
  );

  test('one that ends is waited for', () {
    fakeAsync((time) {
      final work = Completer<void>();
      var isOver = false;
      unawaited(step(work.future).then((_) => isOver = true));
      time.elapse(startStepLimit - const Duration(milliseconds: 1));
      expect(isOver, isFalse);
      work.complete();
      time.flushMicrotasks();
      expect(isOver, isTrue);
      expect(reported, isEmpty);
    });
  });

  test('one that never answers keeps the app no longer than the limit', () {
    fakeAsync((time) {
      var isOver = false;
      unawaited(step(Completer<void>().future).then((_) => isOver = true));
      time.elapse(startStepLimit);
      expect(isOver, isTrue);
      expect(reported, ['Slow start: notifications']);
    });
  });

  test('one that fails after the limit bothers no one', () {
    fakeAsync((time) {
      final work = Completer<void>();
      unawaited(step(work.future));
      time.elapse(startStepLimit);
      work.completeError(StateError('too late'));
      time.flushMicrotasks();
      expect(reported, hasLength(1));
    });
  });
}
