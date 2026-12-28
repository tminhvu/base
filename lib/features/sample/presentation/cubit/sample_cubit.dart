// lib/features/sample/presentation/cubit/sample_cubit.dart
//
// EXAMPLE — part of the sample feature (see
// `../../domain/sample_repository.dart`).
import '../../../../core/exceptions/result.dart';
import '../../../cubit/cubit.dart';
import '../../domain/sample_repository.dart';
import 'sample_state.dart';

class SampleCubit extends BaseCubit<SampleState> {
  SampleCubit(this._repository) : super(const SampleState());

  final SampleRepository _repository;

  /// A second call while the first is still loading does nothing.
  Future<void> load() => runExclusive(() async {
    // `error: null` — a new attempt must not keep the last attempt's error.
    emit(state.copyWith(isLoading: true, error: null));
    final result = await _repository.fetchItems();
    // The page may be gone by now; emitting on a closed cubit throws.
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, items: value));
      case Err(:final failure):
        showFailure(failure);
    }
  });
}
