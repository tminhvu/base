import 'dart:convert';
import 'dart:io';

import 'package:base_app/data/contract/contract.dart';
import 'package:base_app/data/contract/contract_checker.dart';
import 'package:base_app/domain/contract/contract_difference.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../tool/contract/contract_asset.dart';
import '../../../support/contract/watched_contract.dart';

void main() {
  final checker = ContractChecker(
    Contract.fromJson(
      jsonDecode(contractAssetOf(File(fixtureYaml).readAsStringSync())) as Json,
    ),
  );

  /// Kind, field and detail of each difference in an order.
  List<(DifferenceKind, String, String?)> found(
    Object? body, {
    String method = 'GET',
    String path = '/v1/orders/a1',
    int status = 200,
  }) => [
    for (final ContractDifference(:kind, :field, :detail) in checker.answer(
      method: method,
      path: path,
      status: status,
      body: body,
    ))
      (kind, field, detail),
  ];

  Json order() => {
    'id': 'a1',
    'state': 'open',
    'total': 12.5,
    'note': null,
    'payment': {'kind': 'card', 'last4': '4242'},
  };

  group('an answer that follows the YAML has no difference', () {
    test('whatever it holds', () {
      expect(found(order()), isEmpty);
      expect(
        found({
          ...order(),
          'total': 5,
          'note': 'Ring',
          'payment': {'kind': 'cash'},
        }),
        isEmpty,
      );
      expect(
        found({
          'items': [order(), order()],
          'nextCursor': 'x',
        }, path: '/v1/orders'),
        isEmpty,
      );
    });

    test('an error with a code of its status, and no body where none is', () {
      expect(found({'code': 'notFound', 'message': ''}, status: 404), isEmpty);
      expect(found(null, method: 'DELETE', status: 204), isEmpty);
      expect(found('', method: 'DELETE', status: 204), isEmpty);
    });
  });

  group('what is different is named', () {
    test('a field that is missing, of another type or new', () {
      expect(
        found(
          order()
            ..remove('state')
            ..['total'] = '12.5'
            ..['colour'] = 'red',
        ),
        unorderedEquals([
          (DifferenceKind.missingField, 'state', null),
          (DifferenceKind.wrongType, 'total', 'string, not number'),
          (DifferenceKind.unknownField, 'colour', 'string'),
        ]),
      );
    });

    test('a value no list has, and a null where there is none', () {
      expect(found({...order(), 'state': 'lost'}), [
        (DifferenceKind.unknownValue, 'state', 'lost'),
      ]);
      expect(found({...order(), 'id': null}), [
        (DifferenceKind.wrongType, 'id', 'null, not string'),
      ]);
    });

    test('a number or a text that is not as asked', () {
      expect(
        found({
          ...order(),
          'total': -1,
          'note': 'x' * 21,
          'payment': {'kind': 'card', 'last4': '42'},
        }).map((one) => (one.$1, one.$2)),
        unorderedEquals([
          (DifferenceKind.outOfRange, 'total'),
          (DifferenceKind.outOfRange, 'note'),
          (DifferenceKind.outOfRange, 'payment.last4'),
        ]),
      );
    });

    test('one of several shapes is held to the one it is meant to be', () {
      expect(
        found({
          ...order(),
          'payment': {'kind': 'card'},
        }),
        [(DifferenceKind.missingField, 'payment.last4', null)],
      );
      expect(
        found({
          ...order(),
          'payment': {'kind': 'shells'},
        }),
        [(DifferenceKind.unknownValue, 'payment.kind', 'shells')],
      );
    });

    test('the same in every item of a list is one', () {
      expect(
        found({
          'items': [
            for (var i = 0; i < 3; i++) {...order(), 'state': 'lost'},
          ],
          'nextCursor': null,
        }, path: '/v1/orders'),
        [(DifferenceKind.unknownValue, 'items[].state', 'lost')],
      );
    });

    test('a whole answer of another kind, and a body where none is', () {
      expect(found('<html></html>'), [
        (DifferenceKind.wrongType, '', 'string, not object'),
      ]);
      expect(found({'ok': true}, method: 'DELETE', status: 204), [
        (DifferenceKind.unknownField, '', 'a body'),
      ]);
    });
  });

  group('an endpoint', () {
    test('that is not there is told from a thing that is not', () {
      for (final (status, body) in [
        (404, '<html>Not Found</html>'),
        (404, {'error': 'Not Found', 'path': '/v1/orders/a1'}),
        (404, null),
        (405, null),
        (501, ''),
      ]) {
        expect(found(body, status: status), [
          (DifferenceKind.missingEndpoint, '', '$status'),
        ]);
      }
    });

    test('with a status or a code of its own', () {
      expect(found(null, status: 502), [
        (DifferenceKind.unknownStatus, '', '502'),
      ]);
      expect(found({'code': 'teapot', 'message': ''}, status: 404), [
        (DifferenceKind.unknownCode, '', '404 teapot'),
      ]);
    });

    test("that is not the YAML's is not looked at", () {
      expect(found({'any': 1}, path: '/v2/other'), isEmpty);
    });

    test('is named without the id that was in it', () {
      final difference = checker
          .answer(method: 'GET', path: '/v1/orders/a1', status: 502, body: null)
          .single;
      expect(difference.place, 'GET /v1/orders/{orderId}');
      expect(difference.contractVersion, '9.9.9');
    });
  });

  test('nothing the user wrote or owns is in a difference', () {
    const secrets = ['Lan Anh', 'lan@example.com', '7c1d2f7a-9d0b-4b52'];
    final told = [
      ...found({
        'id': 5,
        'note': ['Lan Anh'],
        'state': 'Lan Anh is late',
        '7c1d2f7a-9d0b-4b52': 'lan@example.com',
        'lan@example.com': true,
      }),
      ...found({
        'code': 'Lan Anh lan@example.com',
        'message': 'Lan Anh',
      }, status: 404),
    ].join('\n');
    expect(told, isNotEmpty);
    for (final secret in secrets) {
      expect(told, isNot(contains(secret)));
    }
  });
}
