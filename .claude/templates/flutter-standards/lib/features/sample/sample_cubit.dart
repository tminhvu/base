// lib/features/sample/sample_cubit.dart
// EXAMPLE feature — delete this folder; it documents the
// feature/<x>/{page,cubit,state} convention.
import '../cubit/cubit.dart';
import 'sample_state.dart';

/// Sample cubit extending the shared [BaseCubit].
///
/// `BaseCubit` already provides `showLoading` / `hideLoading` /
/// `showError` / `clearError` on top of [SampleState]; this only adds
/// the feature-specific [increment] transition.
class SampleCubit extends BaseCubit<SampleState> {
  SampleCubit() : super(const SampleState());

  void increment() => emit(state.copyWith(counter: state.counter + 1));
}
