import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/core/exceptions/dio_interceptor.dart';
import 'package:base_app/data/sources/dio_factory.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Marker extends Interceptor {}

void main() {
  test('every request has a limit and the base URL', () {
    final dio = DioFactory.build(env: Env.dev, baseUrl: 'https://api.test');

    expect(dio.options.baseUrl, 'https://api.test');
    expect(dio.options.connectTimeout, isNotNull);
    expect(dio.options.sendTimeout, isNotNull);
    expect(dio.options.receiveTimeout, isNotNull);
  });

  test('the logger comes after the app interceptors', () {
    // So the logged request is the one that goes out, auth header included.
    final marker = _Marker();

    final dio = DioFactory.build(
      env: Env.prod,
      baseUrl: 'https://api.test',
      interceptors: [marker],
    );

    final own = dio.interceptors
        .where((i) => i is _Marker || i is DioInterceptor)
        .toList();
    expect(own.first, same(marker));
    expect(own.last, isA<DioInterceptor>());
  });

  test('each call builds its own Dio', () {
    final first = DioFactory.build(env: Env.dev, baseUrl: 'https://a.test');
    final second = DioFactory.build(env: Env.dev, baseUrl: 'https://b.test');

    expect(first, isNot(same(second)));
    expect(second.options.baseUrl, 'https://b.test');
  });
}
