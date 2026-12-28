import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/data/repositories/repository.dart';
import 'package:base_app/data/sources/fake/fake_backend.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends BaseRepository {
  const _Repository(this.dio);

  final Dio dio;

  /// The failure the app sees for `GET /items`, or null when it worked.
  Future<Failure?> failureOfGet() async {
    final result = await request(() => dio.get<dynamic>('/items'));
    return result.failureOrNull;
  }
}

void main() {
  late FakeBackend backend;
  late Dio dio;

  setUp(() {
    backend = FakeBackend(config: const FakeBackendConfig(delay: Duration.zero))
      ..on('GET', '/items', (_) => [1, 2, 3]);
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend;
  });

  test('a registered endpoint answers with its JSON', () async {
    final response = await dio.get<dynamic>('/items');

    expect(response.data, [1, 2, 3]);
  });

  test('the answer can use the request', () async {
    backend.on('GET', '/echo', (request) => request.queryParameters);

    final response = await dio.get<dynamic>(
      '/echo',
      queryParameters: {'page': '2'},
    );

    expect(response.data, {'page': '2'});
  });

  test('an endpoint with no answer is a 404 that names it', () async {
    await expectLater(
      dio.get<dynamic>('/missing'),
      throwsA(
        isA<DioException>()
            .having((e) => e.response?.statusCode, 'status', 404)
            .having((e) => '${e.response?.data}', 'body', contains('/missing')),
      ),
    );
  });

  test('each failure mode reaches the app as its failure kind', () async {
    final repository = _Repository(dio);
    const expected = {
      FakeFailure.offline: FailureKind.checkConnection,
      FakeFailure.timeout: FailureKind.checkConnection,
      FakeFailure.server: FailureKind.tryLater,
      FakeFailure.unauthorized: FailureKind.signInAgain,
    };

    for (final MapEntry(key: mode, value: kind) in expected.entries) {
      backend.config.value = FakeBackendConfig(
        delay: Duration.zero,
        failure: mode,
      );

      expect((await repository.failureOfGet())?.kind, kind, reason: mode.name);
    }
  });

  test('bad data is an answer of the wrong shape', () async {
    backend.config.value = const FakeBackendConfig(
      delay: Duration.zero,
      failure: FakeFailure.badData,
    );

    final response = await dio.get<dynamic>('/items');

    expect(response.data, isA<Map<String, dynamic>>());
  });

  test('turning the failure off makes the endpoint work again', () async {
    backend.config.value = const FakeBackendConfig(
      delay: Duration.zero,
      failure: FakeFailure.server,
    );
    await expectLater(dio.get<dynamic>('/items'), throwsA(isA<DioException>()));

    backend.config.value = const FakeBackendConfig(delay: Duration.zero);

    expect((await dio.get<dynamic>('/items')).data, [1, 2, 3]);
  });

  test('every answer waits for the delay', () async {
    backend.config.value = const FakeBackendConfig(
      delay: Duration(milliseconds: 60),
    );
    final watch = Stopwatch()..start();

    await dio.get<dynamic>('/items');

    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(50));
  });
}
