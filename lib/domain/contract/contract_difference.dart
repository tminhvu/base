// lib/domain/contract/contract_difference.dart
//
// Where the backend does not do what `api.openapi.yaml` says. For the
// people who build both: the user never hears of it.

import 'package:equatable/equatable.dart';

enum DifferenceKind {
  /// The backend does not have the operation.
  missingEndpoint,

  /// An answer with a status the contract does not give the operation.
  unknownStatus,

  /// An error whose code the contract does not have for its status.
  unknownCode,

  missingField,
  wrongType,

  /// A value a list of the contract does not have.
  unknownValue,

  /// A field the contract does not have.
  unknownField,

  /// Of the right type, and too long, too small or not written as it should be.
  outOfRange,
}

class ContractDifference extends Equatable {
  const ContractDifference({
    required this.kind,
    required this.place,
    required this.contractVersion,
    this.field = '',
    this.detail,
  });

  final DifferenceKind kind;

  /// The operation: `GET /v1/orders/{orderId}`. No ids, which would name the
  /// user's things.
  final String place;

  /// The way to it in the answer, such as `items[].state`; empty for the
  /// whole.
  final String field;

  /// What came, in as far as it says nothing of the user: a status, a code,
  /// types, a value of a list.
  final String? detail;

  /// Of the contract this build was made with. A build that is older than the
  /// backend sees what was added since as different.
  final String contractVersion;

  @override
  List<Object?> get props => [kind, place, field, detail, contractVersion];

  @override
  String toString() {
    final what = [if (field.isNotEmpty) field, ?detail].join(': ');
    return '$place · ${kind.name}${what.isEmpty ? '' : ' · $what'} '
        '(contract $contractVersion)';
  }
}
