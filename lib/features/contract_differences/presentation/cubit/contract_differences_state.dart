// lib/features/contract_differences/presentation/cubit/contract_differences_state.dart
import '../../../../domain/contract/contract_differences.dart';
import '../../../cubit/cubit.dart';

class ContractDifferencesState extends BaseState {
  const ContractDifferencesState({
    this.seen,
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  /// Null until they are read.
  final List<SeenDifference>? seen;

  @override
  ContractDifferencesState copyWith({
    List<SeenDifference>? seen,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return ContractDifferencesState(
      seen: seen ?? this.seen,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, seen];
}
