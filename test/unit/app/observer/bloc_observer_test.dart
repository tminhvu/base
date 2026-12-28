import 'dart:async';

import 'package:base_app/app/observer/bloc_observer.dart';
import 'package:base_app/features/cubit/cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _State extends BaseState {
  const _State({this.count = 0, this.note = '', super.isLoading, super.error});

  final int count;
  final String note;

  @override
  String? get logLabel => count >= 10 ? 'ten or more' : null;

  @override
  _State copyWith({
    int? count,
    String? note,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return _State(
      count: count ?? this.count,
      note: note ?? this.note,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
    );
  }

  @override
  List<Object?> get props => [...super.props, count, note];
}

class _Cubit extends BaseCubit<_State> {
  _Cubit() : super(const _State());

  void setCount(int count) => emit(state.copyWith(count: count));

  void setNote(String note) => emit(state.copyWith(note: note));

  void fail() => addError(StateError('boom'), StackTrace.current);
}

class _QuietCubit extends _Cubit with QuietBloc {}

class _QuietButCountCubit extends _Cubit with QuietBloc {
  @override
  bool logsChange(Change<dynamic> change) =>
      (change.nextState as _State).count !=
      (change.currentState as _State).count;
}

/// What the observer printed while [body] ran on a new [cubit].
List<String> _printed<C extends _Cubit>(
  C Function() create,
  void Function(C cubit) body, {
  BlocLogStyle style = BlocLogStyle.summary,
}) {
  final lines = <String>[];
  final before = Bloc.observer;
  Bloc.observer = AppBlocObserver(style: style);
  try {
    runZoned(
      () {
        final cubit = create();
        body(cubit);
        unawaited(cubit.close());
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => lines.add(line),
      ),
    );
  } finally {
    Bloc.observer = before;
  }
  return lines;
}

void main() {
  test('the summary shows only the field that changed, old → new', () {
    final lines = _printed(_Cubit.new, (cubit) => cubit.setCount(1));

    expect(lines, contains('Bloc Log: _Cubit 0 → 1'));
  });

  test('the summary opens with the label of the new state', () {
    final lines = _printed(_Cubit.new, (cubit) => cubit.setCount(10));

    expect(lines, contains('Bloc Log: _Cubit [ten or more] 0 → 10'));
  });

  test('a long value is cut in the summary', () {
    final lines = _printed(_Cubit.new, (cubit) => cubit.setNote('x' * 200));

    final line = lines.singleWhere((l) => l.contains('→'));
    expect(line, contains('${'x' * 80}…'));
    expect(line, isNot(contains('x' * 81)));
  });

  test('the full style prints both whole states', () {
    final lines = _printed(
      _Cubit.new,
      (cubit) => cubit.setCount(1),
      style: BlocLogStyle.full,
    );

    expect(lines.singleWhere((l) => l.contains('-->')), contains('Change {'));
  });

  test('a quiet cubit logs its life but no change', () {
    final lines = _printed(_QuietCubit.new, (cubit) => cubit.setCount(1));

    expect(lines, [
      'Bloc Log: _QuietCubit created',
      'Bloc Log: _QuietCubit closed',
    ]);
  });

  test('a quiet cubit can keep the changes that matter', () {
    final lines = _printed(_QuietButCountCubit.new, (cubit) {
      cubit
        ..setNote('tick')
        ..setCount(2);
    });

    expect(lines.where((l) => l.contains('→')), [
      'Bloc Log: _QuietButCountCubit 0 → 2',
    ]);
  });

  test('an uncaught cubit error is logged and does not throw here', () {
    final lines = _printed(_Cubit.new, (cubit) => cubit.fail());

    expect(
      lines,
      contains(startsWith('Bloc Log: onError(_Cubit, Bad state: boom')),
    );
  });
}
