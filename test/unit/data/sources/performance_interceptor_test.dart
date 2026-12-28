import 'package:base_app/data/sources/performance_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/fake_http_adapter.dart';

class _MockPerformance extends Mock implements FirebasePerformance {}

class _MockHttpMetric extends Mock implements HttpMetric {}

void main() {
  late _MockPerformance performance;
  late _MockHttpMetric metric;

  Dio dioAnswering(int status) {
    return Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = FakeHttpAdapter(
        (_) => jsonResponse({'ok': status == 200}, status: status),
      )
      ..interceptors.add(PerformanceInterceptor(performance));
  }

  setUpAll(() => registerFallbackValue(HttpMethod.Get));

  setUp(() {
    performance = _MockPerformance();
    metric = _MockHttpMetric();
    when(() => performance.newHttpMetric(any(), any())).thenReturn(metric);
    when(() => metric.start()).thenAnswer((_) async {});
    when(() => metric.stop()).thenAnswer((_) async {});
  });

  test('a request is recorded with its status', () async {
    await dioAnswering(200).post<dynamic>('/orders');

    verifyInOrder([
      () =>
          performance.newHttpMetric('https://api.test/orders', HttpMethod.Post),
      () => metric.start(),
      () => metric.httpResponseCode = 200,
      () => metric.stop(),
    ]);
  });

  test('the query string is left out of the recorded URL', () async {
    await dioAnswering(
      200,
    ).get<dynamic>('/search', queryParameters: {'email': 'a@b.c'});

    verify(
      () =>
          performance.newHttpMetric('https://api.test/search', HttpMethod.Get),
    ).called(1);
  });

  test('a failed request is recorded with its status too', () async {
    await expectLater(
      dioAnswering(503).get<dynamic>('/orders'),
      throwsA(isA<DioException>()),
    );

    verify(() => metric.httpResponseCode = 503).called(1);
    verify(() => metric.stop()).called(1);
  });

  test('a measuring failure never breaks the request', () async {
    when(
      () => performance.newHttpMetric(any(), any()),
    ).thenThrow(StateError('no Firebase app'));

    final response = await dioAnswering(200).get<dynamic>('/orders');

    expect(response.statusCode, 200);
  });
}
