import 'package:base_app/data/sources/app_build_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_adapter.dart';

void main() {
  Future<Map<String, dynamic>> headersWith(
    Future<int?> Function() readBuildNumber,
  ) async {
    final adapter = FakeHttpAdapter((_) => jsonResponse(null));
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter
      ..interceptors.add(
        AppBuildInterceptor(
          platform: 'android',
          readBuildNumber: readBuildNumber,
        ),
      );
    await dio.get<dynamic>('/me');
    await dio.get<dynamic>('/me');
    return adapter.requests.last.headers;
  }

  test('every request says which build of the app asks', () async {
    var reads = 0;
    final headers = await headersWith(() async {
      reads++;
      return 45;
    });

    expect(headers['X-App-Build'], '45');
    expect(headers['X-App-Platform'], 'android');
    expect(reads, 1);
  });

  test('one that can’t be read is left out', () async {
    expect(await headersWith(() async => null), isNot(contains('X-App-Build')));
  });
}
