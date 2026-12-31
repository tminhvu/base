// lib/data/contract/contract.dart
//
// The contract with the backend as far as its answers go, read from the asset
// that `tool/contract/build.dart` makes of the YAML.

typedef Json = Map<String, dynamic>;

class Contract {
  const Contract({
    required this.version,
    required this.errorCodes,
    required this.operations,
    required this.schemas,
  });

  factory Contract.fromJson(Json json) => Contract(
    version: json['version'] as String,
    errorCodes: {
      for (final MapEntry(:key, :value) in (json['errorCodes'] as Json).entries)
        int.parse(key): {...(value as List).cast<String>()},
    },
    operations: [
      for (final operation in (json['operations'] as List).cast<Json>())
        ContractOperation.fromJson(operation),
    ],
    schemas: (json['schemas'] as Json).cast<String, Json>(),
  );

  final String version;

  /// The codes an error can have, by its status.
  final Map<int, Set<String>> errorCodes;

  final List<ContractOperation> operations;

  final Map<String, Json> schemas;

  /// The operation of [method] on [path], with ids in it; null for one the
  /// contract does not have.
  ContractOperation? find(String method, String path) {
    for (final operation in operations) {
      if (operation.isOf(method, path)) return operation;
    }
    return null;
  }

  /// The schema [ref] points to.
  Json at(String ref) => schemas[ref.split('/').last]!;
}

class ContractOperation {
  ContractOperation({
    required this.method,
    required this.path,
    required this.answers,
  }) : _pattern = RegExp('^${path.replaceAll(RegExp(r'\{\w+\}'), '[^/]+')}\$');

  factory ContractOperation.fromJson(Json json) => ContractOperation(
    method: json['method'] as String,
    path: json['path'] as String,
    answers: {
      for (final MapEntry(:key, :value) in (json['answers'] as Json).entries)
        int.parse(key): value as Json?,
    },
  );

  final String method;

  /// With names for its ids: `/v1/orders/{orderId}`.
  final String path;

  /// How the body of each status is written; null for one that has none.
  final Map<int, Json?> answers;

  final RegExp _pattern;

  String get name => '$method $path';

  bool isOf(String method, String path) =>
      method == this.method && _pattern.hasMatch(path);
}
