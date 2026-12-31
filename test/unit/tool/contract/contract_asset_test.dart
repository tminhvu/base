import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../../tool/contract/contract_asset.dart';

String _yaml(String schema) =>
    '''
info: { version: 1.0.0, description: "" }
paths:
  /v1/it:
    get:
      responses:
        '200':
          content: { application/json: { schema: { \$ref: '#/components/schemas/It' } } }
components: { schemas: { It: $schema, Unused: { type: string } } }
''';

Map<String, dynamic> _assetOf(String yaml) =>
    jsonDecode(contractAssetOf(yaml)) as Map<String, dynamic>;

void main() {
  test('the asset is what the YAML says now', () {
    expect(
      File(contractAsset).readAsStringSync(),
      contractAssetOf(File(contractSource).readAsStringSync()),
      reason: 'Run: dart run tool/contract/build.dart',
    );
    // An app that asks someone else's API has none.
  }, skip: !File(contractSource).existsSync());

  test('it has the rules of what is answered, and nothing said for people', () {
    final asset = _assetOf(
      _yaml(
        '{ type: object, description: Said, '
        'properties: { title: { type: string, description: Said } } }',
      ),
    );

    // A field may be called as a word that is said for people.
    expect(asset['schemas'], {
      'It': {
        'type': 'object',
        'properties': {
          'title': {'type': 'string'},
        },
      },
    });
  });

  test('a rule that the app does not check yet is told', () {
    for (final schema in [
      '{ type: integer, multipleOf: 5 }',
      r"{ $ref: '#/components/schemas/It', maxLength: 5 }",
    ]) {
      expect(() => contractAssetOf(_yaml(schema)), throwsFormatException);
    }
  });

  test('a YAML with no operation yet has an asset too', () {
    final asset = _assetOf(
      'info: { version: 1.0.0, description: "" }\n'
      'paths:\n'
      'components: { schemas: {} }\n',
    );

    expect(asset['operations'], isEmpty);
  });
}
