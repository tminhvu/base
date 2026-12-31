// lib/domain/contract/contract_differences.dart

import 'package:equatable/equatable.dart';

import '../../core/exceptions/failure.dart';
import '../../core/exceptions/result.dart';
import 'contract_difference.dart';

/// A difference with when it was seen on this phone.
class SeenDifference extends Equatable {
  const SeenDifference({
    required this.difference,
    required this.firstSeenAt,
    required this.lastSeenAt,
    required this.launches,
  });

  final ContractDifference difference;
  final DateTime firstSeenAt;
  final DateTime lastSeenAt;

  /// In how many launches of the app it was seen.
  final int launches;

  @override
  List<Object?> get props => [difference, firstSeenAt, lastSeenAt, launches];
}

/// The differences between the backend and the contract seen on this phone.
abstract class ContractDifferences {
  /// Records [differences] and tells of them, each once a launch. Never throws,
  /// and nothing waits for it.
  void note(Iterable<ContractDifference> differences);

  /// All of them, the one seen last first, and again when one is added. An
  /// error event is a [CacheFailure].
  Stream<List<SeenDifference>> watch();

  /// Forgets all of them.
  ///
  /// May fail with a [CacheFailure].
  Future<Result<void>> clear();
}
