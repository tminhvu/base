// lib/features/sample/sample_state.dart
// EXAMPLE feature — delete this folder; it documents the
// feature/<x>/{page,cubit,state} convention.
import '../cubit/cubit.dart';

/// Sample state extending [BaseState]; adds a single [counter] field.
///
/// Note how [copyWith] keeps the universal `isLoading` / `error` /
/// `cubitStatus` slots from [BaseState] and returns the concrete
/// [SampleState] type so the `BaseCubit` helpers keep working.
///
/// `error` uses the sentinel of [BaseState]: a `copyWith` that does not
/// mention it keeps the error, and an explicit `error: null` clears it.
class SampleState extends BaseState {
  const SampleState({
    this.counter = 0,
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  final int counter;

  @override
  SampleState copyWith({
    int? counter,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return SampleState(
      counter: counter ?? this.counter,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, counter];
}
