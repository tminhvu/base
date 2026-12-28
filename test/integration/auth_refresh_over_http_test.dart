// The token refresh over real HTTP, with the interceptor as an app wires it:
// no injected retry client, so the repeat uses the interceptor's own Dio.
import 'dart:io';

import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/result.dart';
import 'package:base_app/data/sources/auth_interceptor.dart';
import 'package:base_app/data/sources/auth_token_source.dart';
import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/data/sources/dio_factory.dart';
import 'package:base_app/features/sample/data/sample_repository_impl.dart';
import 'package:base_app/features/sample/domain/sample_item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/local_server.dart';

class _Tokens implements AuthTokenSource {
  _Tokens({this.token, this.afterRefresh});

  String? token;
  final String? afterRefresh;
  int refreshes = 0;

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<String?> refreshAccessToken() async {
    refreshes++;
    return token = afterRefresh;
  }
}

void main() {
  late LocalServer server;
  final seenTokens = <String?>[];

  SampleRepositoryImpl repositoryWith(_Tokens tokens) {
    final dio = DioFactory.build(
      env: Env.dev,
      baseUrl: server.baseUrl,
      interceptors: [AuthInterceptor(tokens: tokens)],
    );
    return SampleRepositoryImpl(api: BaseApi(dio));
  }

  setUp(() async {
    seenTokens.clear();
    server = await LocalServer.start();
    addTearDown(server.stop);
    // A server that accepts only the token `new`.
    server.handler = (request) {
      final token = request.headers.value(HttpHeaders.authorizationHeader);
      seenTokens.add(token);
      return token == 'Bearer new'
          ? respondJson(request, [
              {'id': 1, 'name': 'First'},
            ])
          : respondJson(request, {
              'message': 'Token expired',
            }, status: HttpStatus.unauthorized);
    };
  });

  test('an expired token is refreshed and the request repeated', () async {
    final tokens = _Tokens(token: 'old', afterRefresh: 'new');

    final result = await repositoryWith(tokens).fetchItems();

    expect(result, const Ok([SampleItem(id: 1, name: 'First')]));
    expect(tokens.refreshes, 1);
    expect(seenTokens, ['Bearer old', 'Bearer new']);
  });

  test('a session that is over ends as sign in again', () async {
    final tokens = _Tokens(token: 'old');

    final failure = (await repositoryWith(tokens).fetchItems()).failureOrNull;

    expect(failure, isA<UnauthorizedFailure>());
    expect(failure?.kind, FailureKind.signInAgain);
    expect(seenTokens, ['Bearer old']);
  });

  test('a valid token needs no refresh', () async {
    final tokens = _Tokens(token: 'new');

    final result = await repositoryWith(tokens).fetchItems();

    expect(result.isOk, isTrue);
    expect(tokens.refreshes, 0);
  });
}
