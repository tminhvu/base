// What the app needs of `api.openapi.yaml` to check the backend
// against it: which answers each operation has and how each is written. No
// texts, no examples, nothing of the requests.

import 'dart:convert';

import 'package:yaml/yaml.dart';

const String contractSource = 'api.openapi.yaml';
const String contractAsset = 'assets/contract/contract.json';

const _methods = ['get', 'post', 'put', 'patch', 'delete'];
const _json = 'application/json';

/// The rules `ContractChecker` holds a value to, each kept as it is.
const _rules = {
  r'$ref',
  'type',
  'enum',
  'const',
  'required',
  'pattern',
  'minimum',
  'maximum',
  'minLength',
  'maxLength',
  'minItems',
  'maxItems',
  'minProperties',
};

/// Said for people, and no rule.
const _said = {
  'description',
  'title',
  'example',
  'examples',
  'default',
  // The pattern beside it says the same.
  'format',
};

/// The text of the asset for the YAML [source].
String contractAssetOf(String source) {
  final document = _plain(loadYaml(source))! as Map<String, Object?>;
  final info = document['info']! as Map<String, Object?>;
  final components = document['components']! as Map<String, Object?>;
  // No path yet leaves `paths` empty.
  final paths = document['paths'] as Map<String, Object?>? ?? const {};
  final answers = {
    'operations': [
      for (final MapEntry(key: path, value: item) in paths.entries)
        for (final method in _methods)
          if ((item! as Map)[method] case final Map<String, Object?> operation)
            {
              'method': method.toUpperCase(),
              'path': path,
              'answers': {
                for (final MapEntry(key: status, value: answer)
                    in (operation['responses']! as Map<String, Object?>)
                        .entries)
                  status: _answerOf(answer, components),
              },
            },
    ],
  };
  return jsonEncode({
    'version': info['version'],
    'errorCodes': _errorCodesOf(info['description']! as String),
    ...answers,
    'schemas': _namedIn(
      answers,
      components['schemas']! as Map<String, Object?>,
    ),
  });
}

/// The schemas of [all] that [node] names, and those they name in turn.
Map<String, Object?> _namedIn(Object? node, Map<String, Object?> all) {
  final named = <String, Object?>{};
  void look(Object? node) {
    switch (node) {
      case {r'$ref': final String ref}:
        final name = ref.split('/').last;
        if (named.containsKey(name)) return;
        named[name] = null;
        look(named[name] = _schemaOf(all[name]));
      case Map():
        node.values.forEach(look);
      case List():
        node.forEach(look);
    }
  }

  look(node);
  return named;
}

/// How the body of [answer] is written; null when it has none.
Object? _answerOf(Object? answer, Map<String, Object?> components) {
  final written = switch (answer) {
    {r'$ref': final String ref} => _at(components, [
      'responses',
      ref.split('/').last,
    ]),
    _ => answer,
  };
  final schema = _at(written, ['content', _json, 'schema']);
  return schema == null ? null : _schemaOf(schema);
}

/// The codes of each status, from the table under "Errors".
Map<String, List<String>> _errorCodesOf(String description) {
  final codes = <String, List<String>>{};
  final rows = RegExp(
    r'^\| (\d{3}) \| `(\w+)` \|',
    multiLine: true,
  ).allMatches(description);
  for (final row in rows) {
    codes.putIfAbsent(row[1]!, () => []).add(row[2]!);
  }
  return codes;
}

/// [schema] with its rules alone. Throws for a word that is neither a rule the
/// app checks nor said for people: the checker has to learn it first.
Map<String, Object?> _schemaOf(Object? schema) {
  final rules = _rulesOf(schema! as Map<String, Object?>);
  if (rules.containsKey(r'$ref') && rules.length > 1) {
    throw FormatException(
      'The app does not check what is beside a ref: $rules',
    );
  }
  return rules;
}

Map<String, Object?> _rulesOf(Map<String, Object?> schema) => {
  for (final MapEntry(:key, :value) in schema.entries)
    if (!_said.contains(key) && !key.startsWith('x-'))
      key: switch (key) {
        'properties' => {
          for (final MapEntry(key: name, value: property)
              in (value! as Map<String, Object?>).entries)
            name: _schemaOf(property),
        },
        'items' => _schemaOf(value),
        'additionalProperties' => value is bool ? value : _schemaOf(value),
        'oneOf' ||
        'allOf' => [for (final part in value! as List) _schemaOf(part)],
        'discriminator' => _at(value, ['propertyName']),
        _ when _rules.contains(key) => value,
        _ => throw FormatException(
          'The app does not check "$key" yet. Teach it to ContractChecker '
          '(lib/data/contract/) and add it to the rules here, or write the '
          'schema without it.',
        ),
      },
};

Object? _at(Object? node, List<String> path) =>
    path.fold(node, (node, part) => (node as Map?)?[part]);

/// YAML's maps and lists as Dart's.
Object? _plain(Object? node) => switch (node) {
  YamlMap() => <String, Object?>{
    for (final MapEntry(:key, :value) in node.entries) '$key': _plain(value),
  },
  YamlList() => [for (final item in node) _plain(item)],
  _ => node,
};
