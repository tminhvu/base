// The real client stack against a real HTTP server on this machine:
// DioFactory → retrofit BaseApi → SampleRepositoryImpl → Result.
import 'dart:io';

import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/result.dart';
import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/data/sources/dio_factory.dart';
import 'package:base_app/features/sample/data/sample_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/local_server.dart';
import '../support/sample_items.dart';

void main() {
  late LocalServer server;

  SampleRepositoryImpl repository({Duration? receiveTimeout}) {
    final dio = DioFactory.build(env: Env.dev, baseUrl: server.baseUrl);
    if (receiveTimeout != null) {
      dio.options.receiveTimeout = receiveTimeout;
    }
    return SampleRepositoryImpl(api: BaseApi(dio));
  }

  setUp(() async {
    server = await LocalServer.start();
    addTearDown(server.stop);
  });

  test('a JSON answer becomes entities', () async {
    server.handler = (request) => respondJson(request, sampleItemPageJson);

    final result = await repository().fetchItems();

    expect(result, Ok(sampleItemPage));
    expect(server.requests, ['GET /v1/sample-items']);
  });

  test('a 503 is a server failure the user can try later', () async {
    server.handler = (request) => respondJson(request, {
      'message': 'down for maintenance',
    }, status: HttpStatus.serviceUnavailable);

    final failure = (await repository().fetchItems()).failureOrNull;

    expect(failure, isA<ServerFailure>());
    expect(failure?.kind, FailureKind.tryLater);
  });

  test('a 401 asks the user to sign in again', () async {
    server.handler = (request) => respondJson(request, {
      'message': 'Token expired',
    }, status: HttpStatus.unauthorized);

    final failure = (await repository().fetchItems()).failureOrNull;

    expect(failure, isA<UnauthorizedFailure>());
    expect(failure?.kind, FailureKind.signInAgain);
  });

  test('an item of the wrong shape is a parse failure', () async {
    server.handler = (request) => respondJson(request, {
      ...sampleItemPageJson,
      'items': [
        {'id': 1, 'name': 'First', 'createdAt': '2026-12-29T08:30:00+07:00'},
      ],
    });

    final failure = (await repository().fetchItems()).failureOrNull;

    expect(failure, isA<ParseFailure>());
    expect(failure?.message, startsWith('SampleItemModel.id'));
  });

  test('an answer that is not JSON is a failure, not a crash', () async {
    server.handler = (request) async {
      request.response
        ..headers.contentType = ContentType.json
        ..write('<html>gateway error</html>');
      await request.response.close();
    };

    final result = await repository().fetchItems();

    expect(result.isErr, isTrue);
  });

  test('an answer slower than the limit is a network failure', () async {
    server.handler = (request) async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await respondJson(request, sampleItemPageJson);
    };

    final failure = (await repository(
      receiveTimeout: const Duration(milliseconds: 100),
    ).fetchItems()).failureOrNull;

    expect(failure, isA<NetworkFailure>());
    expect(failure?.kind, FailureKind.checkConnection);
  });

  test('a server that is not there is a network failure', () async {
    final client = repository();
    await server.stop();

    final failure = (await client.fetchItems()).failureOrNull;

    expect(failure, isA<NetworkFailure>());
  });
}
