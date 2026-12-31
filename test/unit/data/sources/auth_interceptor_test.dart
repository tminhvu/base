import 'dart:async';

import 'package:base_app/data/sources/auth_interceptor.dart';
import 'package:base_app/data/sources/auth_token_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_adapter.dart';

/// Holds one token; a refresh replaces it with [afterRefresh].
class _Tokens implements AuthTokenSource {
  _Tokens({this.token, this.afterRefresh});

  String? token;
  String? afterRefresh;
  Exception? readError;
  Exception? refreshError;
  int refreshes = 0;

  @override
  Future<String?> accessToken() async {
    final error = readError;
    if (error != null) {
      throw error;
    }
    return token;
  }

  @override
  Future<String?> refreshAccessToken() async {
    refreshes++;
    final error = refreshError;
    if (error != null) {
      throw error;
    }
    return token = afterRefresh;
  }
}

String? _sentToken(RequestOptions options) =>
    options.headers['Authorization'] as String?;

void main() {
  /// The app's Dio with the interceptor; its repeats go through a second Dio
  /// on the same fake network.
  Dio dioWith(_Tokens tokens, FakeHttpAdapter adapter) {
    final retryDio = Dio()..httpClientAdapter = adapter;
    return Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(tokens: tokens, retryDio: retryDio));
  }

  /// A server that accepts only the token `new`.
  ResponseBody acceptOnlyNew(RequestOptions options) =>
      _sentToken(options) == 'Bearer new'
      ? jsonResponse({'ok': true})
      : jsonResponse({'message': 'Token expired'}, status: 401);

  test('sends the access token as a bearer header', () async {
    final adapter = FakeHttpAdapter((_) => jsonResponse({'ok': true}));
    final dio = dioWith(_Tokens(token: 'abc'), adapter);

    await dio.get<dynamic>('/me');

    expect(_sentToken(adapter.requests.single), 'Bearer abc');
  });

  test('sends no header when nobody is signed in', () async {
    final adapter = FakeHttpAdapter((_) => jsonResponse({'ok': true}));
    final dio = dioWith(_Tokens(), adapter);

    await dio.get<dynamic>('/public');

    expect(_sentToken(adapter.requests.single), isNull);
  });

  test('after a 401 it refreshes once and repeats the request', () async {
    final tokens = _Tokens(token: 'old', afterRefresh: 'new');
    final adapter = FakeHttpAdapter(acceptOnlyNew);
    final dio = dioWith(tokens, adapter);

    final response = await dio.get<dynamic>('/me');

    expect(response.statusCode, 200);
    expect(tokens.refreshes, 1);
    expect(adapter.requests.map(_sentToken), ['Bearer old', 'Bearer new']);
  });

  test('a form is sent again too, with its file', () async {
    final tokens = _Tokens(token: 'old', afterRefresh: 'new');
    final adapter = FakeHttpAdapter(acceptOnlyNew);
    final dio = dioWith(tokens, adapter);

    final response = await dio.post<dynamic>(
      '/recordings',
      data: FormData.fromMap({
        'title': 'Lesson 1',
        'audio': MultipartFile.fromBytes([1, 2, 3], filename: 'one.wav'),
      }),
    );

    expect(response.statusCode, 200);
    final sent = [
      for (final request in adapter.requests) request.data as FormData,
    ];
    expect(sent, hasLength(2));
    expect(sent.last.fields.single.value, 'Lesson 1');
    expect(sent.last.files.single.value.length, 3);
  });

  test('requests refused together share one refresh', () async {
    final tokens = _Tokens(token: 'old', afterRefresh: 'new');
    // Holds the first answers until both requests are out, so both carry
    // the old token.
    final bothSent = Completer<void>();
    late final FakeHttpAdapter adapter;
    adapter = FakeHttpAdapter((options) async {
      if (_sentToken(options) == 'Bearer old') {
        if (adapter.requests.length == 2) {
          bothSent.complete();
        }
        await bothSent.future;
      }
      return acceptOnlyNew(options);
    });
    final dio = dioWith(tokens, adapter);

    final responses = await Future.wait([
      dio.get<dynamic>('/a'),
      dio.get<dynamic>('/b'),
    ]);

    expect(responses.map((r) => r.statusCode), [200, 200]);
    expect(tokens.refreshes, 1);
    expect(adapter.requests, hasLength(4));
  });

  test('the 401 goes to the caller when the session is over', () async {
    final tokens = _Tokens(token: 'old');
    final adapter = FakeHttpAdapter(acceptOnlyNew);
    final dio = dioWith(tokens, adapter);

    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(tokens.refreshes, 1);
    expect(adapter.requests, hasLength(1));
  });

  test('a repeat that is refused too is not tried again', () async {
    final tokens = _Tokens(token: 'old', afterRefresh: 'still-refused');
    final adapter = FakeHttpAdapter(acceptOnlyNew);
    final dio = dioWith(tokens, adapter);

    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(tokens.refreshes, 1);
    expect(adapter.requests, hasLength(2));
  });

  test('a refresh that throws leaves the 401 for the caller', () async {
    final tokens = _Tokens(token: 'old')..refreshError = Exception('offline');
    final dio = dioWith(tokens, FakeHttpAdapter(acceptOnlyNew));

    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
  });

  test(
    'a token that cannot be read fails the request, not the queue',
    () async {
      final tokens = _Tokens(token: 'abc')..readError = Exception('keystore');
      final adapter = FakeHttpAdapter((_) => jsonResponse({'ok': true}));
      final dio = dioWith(tokens, adapter);

      await expectLater(dio.get<dynamic>('/me'), throwsA(isA<DioException>()));
      expect(adapter.requests, isEmpty);

      tokens.readError = null;
      final response = await dio.get<dynamic>('/me');

      expect(response.statusCode, 200);
    },
  );

  test('a token that can’t be had now fails as no connection', () async {
    final tokens = _Tokens()..readError = const AuthTokenUnavailable('offline');
    final adapter = FakeHttpAdapter((_) => jsonResponse({'ok': true}));

    await expectLater(
      dioWith(tokens, adapter).get<dynamic>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
    expect(adapter.requests, isEmpty);
  });

  test('other errors pass through without a refresh', () async {
    final tokens = _Tokens(token: 'abc');
    final dio = dioWith(
      tokens,
      FakeHttpAdapter((_) => jsonResponse({'message': 'Nope'}, status: 403)),
    );

    await expectLater(dio.get<dynamic>('/me'), throwsA(isA<DioException>()));
    expect(tokens.refreshes, 0);
  });
}
