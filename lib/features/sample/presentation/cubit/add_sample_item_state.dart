// lib/features/sample/presentation/cubit/add_sample_item_state.dart
//
// EXAMPLE — part of the sample feature (see
// `../../domain/sample_repository.dart`).
import '../../../cubit/cubit.dart';
import '../../domain/sample_item.dart';

class AddSampleItemState extends BaseState {
  const AddSampleItemState({
    this.added,
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  /// The one added last; null before any.
  final SampleItem? added;

  @override
  AddSampleItemState copyWith({
    SampleItem? added,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return AddSampleItemState(
      added: added ?? this.added,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, added];
}
