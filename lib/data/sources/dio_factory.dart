// lib/data/sources/dio_factory.dart
//
// Central Dio builder. One place to add global interceptors, timeouts,
// and env-conditional logging.
//
// Wired from `lib/app/di/di.dart` — kept out of the DI file so the
// interceptor stack stays readable as it grows. Build one Dio per backend
// (different base URL / auth) rather than repeating BaseOptions inline.

import 'package:dio/dio.dart';

import '../../core/enum/env_enum.dart';
import '../../core/exceptions/dio_interceptor.dart';

class DioFactory {
  DioFactory._();

  /// Builds a Dio instance for the given [env] with the base URL,
  /// timeouts, and interceptors already installed.
  ///
  /// Interceptor order matters — Dio runs request-side top→bottom and
  /// response-side bottom→top. Put auth / header injectors BEFORE the
  /// logger so the logged request is the final outgoing one.
  ///
  /// [DioInterceptor] is a no-op in release (it gates on `kDebugMode`
  /// internally) and masks sensitive headers even in debug.
  static Dio build({
    required Env env,
    required String baseUrl,
    List<Interceptor> interceptors = const [],
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 10),
      ),
    );

    dio.interceptors
      ..addAll(interceptors)
      ..add(DioInterceptor());

    return dio;
  }
}
