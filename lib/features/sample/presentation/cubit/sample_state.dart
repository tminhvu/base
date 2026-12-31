// lib/features/sample/presentation/cubit/sample_state.dart
//
// EXAMPLE — part of the sample feature (see
// `../../domain/sample_repository.dart`).
import '../../../cubit/cubit.dart';
import '../../domain/sample_item.dart';

class SampleState extends BaseState {
  const SampleState({
    this.page = const SampleItemPage(),
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  /// The pages read so far.
  final SampleItemPage page;

  List<SampleItem> get items => page.items;

  bool get hasMore => page.nextCursor != null;

  @override
  SampleState copyWith({
    SampleItemPage? page,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return SampleState(
      page: page ?? this.page,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, page];
}
