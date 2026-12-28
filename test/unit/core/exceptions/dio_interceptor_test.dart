import 'package:base_app/core/exceptions/dio_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/captured_logs.dart';
import '../../../support/fake_http_adapter.dart';

void main() {
  Dio dioAnswering(Object? body, {int status = 200}) {
    return Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = FakeHttpAdapter(
        (_) => jsonResponse(body, status: status),
      )
      ..interceptors.add(DioInterceptor());
  }

  test('a token in a header never reaches the log', () async {
    const token = 'Bearer secret-token-0123456789';
    const apiKey = 'key-abcdefghijklmnop';

    final logs = await captureLogs(
      () => dioAnswering({'ok': true}).get<dynamic>(
        '/me',
        options: Options(
          headers: {'Authorization': token, 'X-Api-Key': apiKey},
        ),
      ),
    );

    final all = logs.join('\n');
    expect(all, isNot(contains('secret-token')));
    expect(all, isNot(contains(apiKey)));
    // Still told apart: the first and the last four characters stay.
    expect(all, contains('Bear…6789'));
  });

  test('a short secret is hidden whole', () async {
    final logs = await captureLogs(
      () => dioAnswering({
        'ok': true,
      }).get<dynamic>('/me', options: Options(headers: {'Cookie': 'abc123'})),
    );

    final all = logs.join('\n');
    expect(all, isNot(contains('abc123')));
    expect(all, contains('***'));
  });

  test('the request, its answer and its time share one id', () async {
    final logs = await captureLogs(
      () => dioAnswering({'ok': true}).get<dynamic>('/me'),
    );

    expect(
      logs,
      contains(matches(RegExp(r'^REQ \[0001\] GET https://api\.test/me$'))),
    );
    expect(
      logs,
      contains(
        matches(
          RegExp(r'^RES \[0001\] 200 GET https://api\.test/me \(\d+ms\)$'),
        ),
      ),
    );
  });

  test('a failed request is logged with its status', () async {
    final logs = await captureLogs(() async {
      await expectLater(
        dioAnswering({'message': 'gone'}, status: 404).get<dynamic>('/me'),
        throwsA(isA<DioException>()),
      );
    });

    expect(
      logs,
      contains(matches(RegExp(r'^ERR \[0001\] badResponse 404 GET'))),
    );
  });

  test('a long body is cut', () async {
    final logs = await captureLogs(
      () => dioAnswering({'text': 'x' * 5000}).get<dynamic>('/big'),
    );

    final body = logs.singleWhere((line) => line.contains('resp-data'));
    expect(body.length, lessThan(2200));
    expect(body, contains('chars)'));
  });
}
