// lib/data/contract/contract_checker.dart
//
// Holds what the backend sent to the contract, and says each way in which it is
// different. A validator of JSON Schema says yes or no, and quotes the whole
// answer in its reasons; this one names the field and nothing of the user,
// and finds what the contract does not have too.

import '../../domain/contract/contract_difference.dart';
import 'contract.dart';

class ContractChecker {
  const ContractChecker(this._contract);

  final Contract _contract;

  /// How the answer to [method] on [path] is different; empty for a path that is
  /// not the contract's.
  Set<ContractDifference> answer({
    required String method,
    required String path,
    required int status,
    required Object? body,
  }) {
    final operation = _contract.find(method, path);
    if (operation == null) return const {};
    final found = _Findings(operation.name, _contract.version);
    final code = _codeIn(body);
    final isKnown = operation.answers.containsKey(status);
    if (_isNoEndpoint(status) && code == null) {
      found.add(DifferenceKind.missingEndpoint, '', '$status');
    } else if (!isKnown) {
      found.add(DifferenceKind.unknownStatus, '', _with(status, code));
    } else {
      final codes = _contract.errorCodes[status];
      if (code != null && codes != null && !codes.contains(code)) {
        found.add(DifferenceKind.unknownCode, '', _with(status, code));
      }
      final schema = operation.answers[status];
      if (schema != null) {
        _check(schema, body, '', found);
      } else if (body != null && body != '') {
        found.add(DifferenceKind.unknownField, '', 'a body');
      }
    }
    return found.all;
  }

  /// What a server says of a route it does not have. For a thing it does not
  /// have the contract gives a code.
  static bool _isNoEndpoint(int status) =>
      status == 404 || status == 405 || status == 501;

  static String? _codeIn(Object? body) => switch (body) {
    {'code': final String code} => code,
    _ => null,
  };

  static String _with(int status, String? code) =>
      code == null ? '$status' : '$status ${_shown(code)}';

  /// A value of a list is a word. Anything else can be the user's.
  static bool _isPlain(String value) => _plain.hasMatch(value);
  static final RegExp _plain = RegExp(r'^[A-Za-z][A-Za-z0-9_.-]{0,39}$');

  /// A field's name. One that is not written so is a value, such as an id.
  static final RegExp _name = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,39}$');
  static String _shown(Object? value) => switch (value) {
    final String text when !_isPlain(text) => 'a text',
    String() || num() || bool() => '$value',
    _ => _typeOf(value),
  };

  void _check(Json schema, Object? value, String field, _Findings found) {
    // It stands alone, which `tool/contract/` sees to.
    if (schema[r'$ref'] case final String ref) {
      return _check(_contract.at(ref), value, field, found);
    }
    if (schema['oneOf'] case final List<dynamic> kinds) {
      return _checkOneOf(kinds.cast<Json>(), value, field, found);
    }
    // The parts of an object are looked at as one: what one part does not have,
    // another can.
    if (schema['allOf'] case final List<dynamic> parts when value is! Map) {
      for (final part in parts) {
        _check(part as Json, value, field, found);
      }
      return;
    }
    if (!_isOfType(schema, value, field, found)) return;
    if (schema.containsKey('const') && value != schema['const']) {
      found.add(DifferenceKind.unknownValue, field, _shown(value));
    }
    if (schema['enum'] case final List<dynamic> values
        when !values.contains(value)) {
      found.add(DifferenceKind.unknownValue, field, _shown(value));
    }
    switch (value) {
      case String():
        _checkText(schema, value, field, found);
      case num():
        _checkRange(schema, value, field, found);
      case List():
        _checkSize(schema, value.length, 'Items', field, found);
        if (schema['items'] case final Json items) {
          for (final item in value) {
            _check(items, item, '$field[]', found);
          }
        }
      case Map():
        _checkObject(schema, value, field, found);
    }
  }

  /// Against the one [value] is meant to be: the one its parts are told apart
  /// by, else the one it is closest to.
  void _checkOneOf(
    List<Json> kinds,
    Object? value,
    String field,
    _Findings found,
  ) {
    final (:candidates, :tellBy) = _candidatesOf(kinds, value);
    if (tellBy != null && candidates.isEmpty && value is Map) {
      found.add(
        DifferenceKind.unknownValue,
        _in(field, tellBy),
        _shown(value[tellBy]),
      );
      return;
    }
    _Findings? closest;
    for (final kind in candidates.isEmpty ? kinds : candidates) {
      final tried = found.apart();
      _check(kind, value, field, tried);
      if (tried.all.isEmpty) return;
      if (closest == null || tried.all.length < closest.all.length) {
        closest = tried;
      }
    }
    if (closest != null) found.addAll(closest);
  }

  /// The [kinds] with the constant fields [value] has, and the field that tells
  /// them apart; all of them when none does.
  ({List<Json> candidates, String? tellBy}) _candidatesOf(
    List<Json> kinds,
    Object? value,
  ) {
    if (value is! Map) return (candidates: kinds, tellBy: null);
    final objects = [
      for (final kind in kinds)
        if (_propertiesOf(kind) case final properties
            when properties.isNotEmpty)
          (kind: kind, properties: properties),
    ];
    final tellBy = objects.firstOrNull?.properties.entries
        .where((property) => property.value.containsKey('const'))
        .firstOrNull
        ?.key;
    if (tellBy == null) return (candidates: kinds, tellBy: null);
    return (
      candidates: [
        for (final (:kind, :properties) in objects)
          if (properties[tellBy]?['const'] == value[tellBy]) kind,
      ],
      tellBy: tellBy,
    );
  }

  void _checkObject(
    Json schema,
    Map<dynamic, dynamic> value,
    String field,
    _Findings found,
  ) {
    if (schema['minProperties'] case final int least
        when value.length < least) {
      found.add(DifferenceKind.outOfRange, field, 'fewer than $least fields');
    }
    for (final name in _requiredOf(schema)) {
      if (!value.containsKey(name)) {
        found.add(DifferenceKind.missingField, _in(field, name));
      }
    }
    final properties = _propertiesOf(schema);
    final others = schema['additionalProperties'];
    for (final MapEntry(:key, value: part) in value.entries) {
      final name = '$key';
      if (properties[name] case final Json property) {
        _check(property, part, _in(field, name), found);
      } else if (others is Json) {
        // Its names are values, as the languages of a text are.
        _check(others, part, _in(field, '*'), found);
      } else if (properties.isNotEmpty) {
        found.add(
          DifferenceKind.unknownField,
          _in(field, _name.hasMatch(name) ? name : '*'),
          _typeOf(part),
        );
      }
    }
  }

  /// Every field of [schema], its parts' (`allOf`) among them. A later part can
  /// say more of a field than an earlier one.
  Map<String, Json> _propertiesOf(Json schema) => {
    if (schema[r'$ref'] case final String ref)
      ..._propertiesOf(_contract.at(ref)),
    if (schema['allOf'] case final List<dynamic> parts)
      for (final part in parts) ..._propertiesOf(part as Json),
    if (schema['properties'] case final Json properties)
      for (final MapEntry(:key, :value) in properties.entries)
        key: value as Json,
  };

  Set<String> _requiredOf(Json schema) => {
    if (schema[r'$ref'] case final String ref)
      ..._requiredOf(_contract.at(ref)),
    if (schema['allOf'] case final List<dynamic> parts)
      for (final part in parts) ..._requiredOf(part as Json),
    if (schema['required'] case final List<dynamic> names)
      ...names.cast<String>(),
  };

  static bool _isOfType(
    Json schema,
    Object? value,
    String field,
    _Findings found,
  ) {
    final wanted = switch (schema['type']) {
      final String type => [type],
      final List<dynamic> types => types.cast<String>(),
      _ => const <String>[],
    };
    final type = _typeOf(value);
    final fits =
        wanted.isEmpty ||
        wanted.contains(type) ||
        (type == 'integer' && wanted.contains('number'));
    if (!fits) {
      found.add(
        DifferenceKind.wrongType,
        field,
        '$type, not ${wanted.join(' or ')}',
      );
    }
    return fits;
  }

  static String _typeOf(Object? value) => switch (value) {
    null => 'null',
    bool() => 'boolean',
    int() => 'integer',
    // `5.0` is a whole number in JSON.
    double() => value == value.roundToDouble() ? 'integer' : 'number',
    String() => 'string',
    List() => 'array',
    _ => 'object',
  };

  static void _checkText(
    Json schema,
    String value,
    String field,
    _Findings found,
  ) {
    final pattern = schema['pattern'];
    if (pattern is String && !RegExp(pattern).hasMatch(value)) {
      found.add(DifferenceKind.outOfRange, field, 'not written as asked');
    }
    _checkSize(schema, value.runes.length, 'Length', field, found);
  }

  static void _checkSize(
    Json schema,
    int size,
    String what,
    String field,
    _Findings found,
  ) {
    if (schema['min$what'] case final int least when size < least) {
      found.add(DifferenceKind.outOfRange, field, '$size, at least $least');
    }
    if (schema['max$what'] case final int most when size > most) {
      found.add(DifferenceKind.outOfRange, field, '$size, at most $most');
    }
  }

  static void _checkRange(
    Json schema,
    num value,
    String field,
    _Findings found,
  ) {
    if (schema['minimum'] case final num least when value < least) {
      found.add(DifferenceKind.outOfRange, field, 'under $least');
    }
    if (schema['maximum'] case final num most when value > most) {
      found.add(DifferenceKind.outOfRange, field, 'over $most');
    }
  }

  static String _in(String field, String name) =>
      field.isEmpty ? name : '$field.$name';
}

/// The differences found in one answer: the same in every item of a list is one.
class _Findings {
  _Findings(this._place, this._version);

  final String _place;
  final String _version;
  final Set<ContractDifference> all = {};

  void add(DifferenceKind kind, String field, [String? detail]) => all.add(
    ContractDifference(
      kind: kind,
      place: _place,
      field: field,
      detail: detail,
      contractVersion: _version,
    ),
  );

  void addAll(_Findings others) => all.addAll(others.all);

  /// For the same answer, to be thrown away or added.
  _Findings apart() => _Findings(_place, _version);
}
