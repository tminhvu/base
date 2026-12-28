// lib/features/sample/presentation/cubit/sample_state.dart
//
// EXAMPLE — part of the sample feature (see
// `../../domain/sample_repository.dart`).
import '../../../cubit/cubit.dart';
import '../../domain/sample_item.dart';

class SampleState extends BaseState {
  const SampleState({
    this.items = const [],
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  final List<SampleItem> items;

  @override
  SampleState copyWith({
    List<SampleItem>? items,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return SampleState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, items];
}
