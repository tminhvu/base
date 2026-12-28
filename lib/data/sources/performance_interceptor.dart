// lib/data/sources/performance_interceptor.dart

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_performance/firebase_performance.dart';

/// Records each Dio request in Firebase Performance Monitoring: its time and
/// its status, per URL. The SDK does not see Dart's own HTTP client, so
/// without this only the app start is recorded.
///
/// Measuring never changes a request: every failure in here is swallowed.
/// The query string is left out of the recorded URL, because it can hold
/// user data.
class PerformanceInterceptor extends Interceptor {
  PerformanceInterceptor(this._performance);

  final FirebasePerformance _performance;

  static const _metricKey = '_performanceMetric';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      final method = _methodOf(options.method);
      if (method != null) {
        final uri = options.uri;
        final url = Uri(
          scheme: uri.scheme,
          host: uri.host,
          port: uri.hasPort ? uri.port : null,
          path: uri.path,
        );
        final metric = _performance.newHttpMetric(url.toString(), method);
        options.extra[_metricKey] = metric;
        unawaited(metric.start().catchError((Object _) {}));
      }
    } on Object catch (_) {
      // Not measured; the request goes on.
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _stop(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _stop(err.requestOptions, err.response?.statusCode);
    handler.next(err);
  }

  void _stop(RequestOptions options, int? statusCode) {
    final metric = options.extra.remove(_metricKey);
    if (metric is! HttpMetric) return;
    try {
      metric.httpResponseCode = statusCode;
      unawaited(metric.stop().catchError((Object _) {}));
    } on Object catch (_) {
      // Not measured.
    }
  }

  static HttpMethod? _methodOf(String name) {
    for (final method in HttpMethod.values) {
      if (method.name.toLowerCase() == name.toLowerCase()) return method;
    }
    return null;
  }
}
