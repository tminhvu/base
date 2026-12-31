// lib/data/contract/contract_difference_exception.dart

import '../../domain/contract/contract_difference.dart';

/// A [ContractDifference] as Crashlytics takes it.
class ContractDifferenceException implements Exception {
  const ContractDifferenceException(this.difference);

  final ContractDifference difference;

  @override
  String toString() => 'The backend differs from the contract: $difference';
}
