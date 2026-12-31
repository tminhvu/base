// The check beside the app's use of an answer, over the app's own Dio.
import 'dart:io';

import 'package:base_app/data/contract/contract_watch.dart';
import 'package:base_app/data/sources/contract_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/contract/watched_contract.dart';
import '../../../support/fake_http_adapter.dart';

void main() {
  late WatchedContract contract;
  setUp(() => contract = WatchedContract.fixture());

  /// Lets what is looked at beside the app come to its end.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  Dio dioAnswering(Object? body, {int status = 200}) =>
      Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = FakeHttpAdapter(
          (_) => jsonResponse(body, status: status),
        )
        ..interceptors.add(ContractInterceptor(() => contract.checker));

  test('an answer is held to the YAML and passed on as it is', () async {
    final body = {'items': <Object>[], 'pages': 3};

    final response = await dioAnswering(body).get<dynamic>('/v1/orders');
    await settle();

    expect(response.data, body);
    expect(
      contract.said,
      unorderedEquals([
        'GET /v1/orders · missingField · nextCursor',
        'GET /v1/orders · unknownField · pages · integer',
      ]),
    );
  });

  test('so is an error', () async {
    final dio = dioAnswering({'code': 'teapot', 'message': ''}, status: 503);

    await expectLater(
      dio.get<dynamic>('/v1/orders'),
      throwsA(isA<DioException>()),
    );
    await settle();

    expect(contract.said, ['GET /v1/orders · unknownCode · 503 teapot']);
  });

  test('a long list is looked through to its end', () async {
    contract.checker.answered(
      method: 'GET',
      path: '/v1/orders',
      status: 200,
      body: {
        'items': [
          for (var i = 0; i < 200; i++)
            {
              'id': '$i',
              'state': i == 199 ? 'lost' : 'open',
              'total': 1,
              'note': null,
              'payment': {'kind': 'cash'},
            },
        ],
        'nextCursor': null,
      },
    );
    await settle();

    expect(contract.said, [
      'GET /v1/orders · unknownValue · items[].state · lost',
    ]);
  });

  test('an app that can’t read its YAML goes on as before', () async {
    ContractWatch(
      readContract: () => throw const FileSystemException('gone'),
      differences: () => contract,
    ).answered(method: 'GET', path: '/v1/orders', status: 200, body: null);
    await settle();

    expect(contract.found, isEmpty);
  });
}
