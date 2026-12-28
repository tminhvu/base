// lib/core/exceptions/dio_interceptor.dart

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../shared/utils/logger_helper.dart';

/// Logs request / response / error through the project [logger]: REQUEST at
/// `warning`, RESPONSE at `trace`, ERROR at `error` — so they're easy to tell
/// apart in the console by level.
///
/// - No-op in release builds (gated on [kDebugMode]).
/// - Masks Authorization / x-api-key / Cookie — tokens never reach the log.
/// - Stamps a request id on `options.extra` to correlate concurrent requests.
/// - Measures each request's duration.
/// - Truncates long bodies so the console isn't spammed.
class DioInterceptor extends Interceptor {
  static const _idKey = '_reqId';
  static const _startKey = '_reqStart';
  static const _maxBodyChars = 2000;

  /// Header names (lower-case) whose values are masked before logging.
  /// Add your API-key header here (e.g. `x-api-key`).
  static const _sensitiveHeaders = {
    'authorization',
    'x-api-key',
    'cookie',
    'set-cookie',
  };

  int _seq = 0;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!kDebugMode) {
      handler.next(options);
      return;
    }

    final id = (++_seq).toString().padLeft(4, '0');
    options.extra[_idKey] = id;
    options.extra[_startKey] = DateTime.now();

    logger.w('REQ [$id] ${options.method} ${options.uri}');
    if (options.queryParameters.isNotEmpty) {
      logger.w('  query: ${options.queryParameters}');
    }
    logger.w('  headers: ${_maskHeaders(options.headers)}');
    if (options.data != null) {
      logger.w('  body: ${_truncate(_stringify(options.data))}');
    }

    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (!kDebugMode) {
      handler.next(response);
      return;
    }

    final opts = response.requestOptions;
    final id = opts.extra[_idKey] as String? ?? '----';
    final ms = _elapsedMs(opts);

    logger.t(
      'RES [$id] ${response.statusCode} ${opts.method} ${opts.uri} (${ms}ms)',
    );
    logger.t('  resp-headers: ${response.headers.map}');
    logger.t('  resp-data: ${_truncate(_stringify(response.data))}');

    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (!kDebugMode) {
      handler.next(err);
      return;
    }

    final opts = err.requestOptions;
    final id = opts.extra[_idKey] as String? ?? '----';
    final ms = _elapsedMs(opts);
    final status = err.response?.statusCode;

    logger.e(
      'ERR [$id] ${err.type.name} '
      '${status ?? '-'} ${opts.method} ${opts.uri} (${ms}ms)',
    );
    logger.e('  message: ${err.message}');
    if (err.response?.data != null) {
      logger.e('  err-data: ${_truncate(_stringify(err.response!.data))}');
    }

    handler.next(err);
  }

  int _elapsedMs(RequestOptions opts) {
    final start = opts.extra[_startKey];
    if (start is DateTime) {
      return DateTime.now().difference(start).inMilliseconds;
    }
    return -1;
  }

  Map<String, dynamic> _maskHeaders(Map<String, dynamic> headers) {
    final masked = <String, dynamic>{};
    headers.forEach((key, value) {
      if (_sensitiveHeaders.contains(key.toLowerCase()) &&
          value is String &&
          value.isNotEmpty) {
        masked[key] = _maskSecret(value);
      } else {
        masked[key] = value;
      }
    });
    return masked;
  }

  String _maskSecret(String value) {
    if (value.length <= 8) {
      return '***';
    }
    return '${value.substring(0, 4)}…${value.substring(value.length - 4)}';
  }

  String _stringify(Object? data) {
    if (data == null) {
      return 'null';
    }
    if (data is String) {
      return data;
    }
    try {
      return const JsonEncoder.withIndent('  ').convert(data);
    } catch (_) {
      return data.toString();
    }
  }

  String _truncate(String s) {
    if (s.length <= _maxBodyChars) {
      return s;
    }
    return '${s.substring(0, _maxBodyChars)}… (+${s.length - _maxBodyChars} chars)';
  }
}
