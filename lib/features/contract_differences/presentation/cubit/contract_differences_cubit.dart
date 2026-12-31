// lib/features/contract_differences/presentation/cubit/contract_differences_cubit.dart
import 'dart:async';

import '../../../../core/exceptions/error_text.dart';
import '../../../../core/exceptions/failure.dart';
import '../../../../core/exceptions/result.dart';
import '../../../../domain/contract/contract_differences.dart';
import '../../../cubit/cubit.dart';
import 'contract_differences_state.dart';

/// Where the backend was different from `api.openapi.yaml`, as seen on this
/// phone. Page-scoped.
class ContractDifferencesCubit extends BaseCubit<ContractDifferencesState> {
  ContractDifferencesCubit(this._differences)
    : super(const ContractDifferencesState()) {
    _seen = _differences.watch().listen(
      (seen) => emit(state.copyWith(seen: seen, error: null)),
      onError: (Object error, StackTrace stackTrace) => showFailure(
        error is Failure
            ? error
            : UnknownFailure(errorText(error), stackTrace: stackTrace),
      ),
    );
  }

  final ContractDifferences _differences;
  late final StreamSubscription<List<SeenDifference>> _seen;

  /// Forgets all of them; the list follows.
  Future<void> clear() => runExclusive(() async {
    final result = await _differences.clear();
    if (isClosed) return;
    if (result case Err(:final failure)) showFailure(failure);
  });

  @override
  Future<void> close() async {
    await _seen.cancel();
    return super.close();
  }
}
