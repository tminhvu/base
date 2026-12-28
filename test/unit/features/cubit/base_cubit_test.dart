import 'dart:async';
import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/features/cubit/cubit.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _State extends BaseState {
  const _State({super.isLoading, super.error, super.cubitStatus});

  @override
  _State copyWith({
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return _State(
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }
}

class _Cubit extends BaseCubit<_State> {
  _Cubit([super.initialState = const _State()]);
}

void main() {
  // With no router registered, the cubit's texts are the English ones.
  final en = lookupAppLocalizations(const Locale('en'));

  late _Cubit cubit;

  setUp(() {
    cubit = _Cubit(const _State(isLoading: true));
    addTearDown(cubit.close);
  });

  test('showFailure stops loading and shows the text of the kind', () {
    cubit.showFailure(const NetworkFailure('errno 7'));

    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, en.error_check_connection);
  });

  test('runExclusive drops a second run while the first is out', () async {
    final first = Completer<void>();
    var runs = 0;
    Future<void> action() {
      runs++;
      return first.future;
    }

    final running = cubit.runExclusive(action);
    await cubit.runExclusive(action);
    expect(runs, 1);

    first.complete();
    await running;
    await cubit.runExclusive(() async => runs++);

    expect(runs, 2);
  });

  test('runExclusive is free again after an action that throws', () async {
    await expectLater(
      cubit.runExclusive(() async => throw StateError('boom')),
      throwsStateError,
    );
    var ran = false;

    await cubit.runExclusive(() async => ran = true);

    expect(ran, isTrue);
  });

  test('an action over its limit ends as a failure to retry', () async {
    final never = Completer<void>();

    await cubit.runExclusive(
      () => never.future,
      limit: const Duration(milliseconds: 10),
    );

    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, en.error_check_connection);
  });

  test('showFailure for a cancelled request stops loading, no error', () {
    cubit.showFailure(const CancelledFailure());

    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('showError stops loading', () {
    cubit.showError('boom');

    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, 'boom');
  });

  test('showLoading keeps the error; clearError removes it', () {
    cubit
      ..showError('boom')
      ..showLoading();
    expect(cubit.state.isLoading, isTrue);
    expect(cubit.state.error, 'boom');

    cubit.clearError();

    expect(cubit.state.error, isNull);
    expect(cubit.state.isLoading, isTrue);
  });

  test('a cubit status is shown, then hidden', () {
    cubit.showCubitStatus(status: CubitStatus.snackbar);
    expect(cubit.state.cubitStatus, CubitStatus.snackbar);

    cubit.hideCubitStatus();

    expect(cubit.state.cubitStatus, CubitStatus.none);
  });
}
