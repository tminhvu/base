// lib/data/sources/auth_interceptor.dart
//
// Passed to `DioFactory.build` in `lib/app/di/di.dart`, with the token source
// of the app's own backend.

import 'package:dio/dio.dart';

import '../../core/shared/utils/logger_helper.dart';
import 'auth_token_source.dart';

/// Sends the access token with every request and, when the server answers
/// 401, gets a new one and repeats the request once.
///
/// A [QueuedInterceptor] handles one error at a time, so requests that fail
/// together share one refresh: the first refreshes, the next ones find a
/// token newer than the one they sent and only repeat.
///
/// A 401 that is left (no new token, or the repeat refused too) goes on to
/// the caller, where `BaseRepository` maps it to `UnauthorizedFailure`.
class AuthInterceptor extends QueuedInterceptor {
  /// The repeat goes through [retryDio], a Dio without this interceptor: on
  /// the same Dio, a repeat that fails would wait for this error handler,
  /// which is waiting for the repeat. Pass one when the app's Dio has a
  /// custom `httpClientAdapter` (e.g. certificate pinning).
  AuthInterceptor({required AuthTokenSource tokens, Dio? retryDio})
    : _tokens = tokens,
      _retryDio = retryDio ?? Dio();

  final AuthTokenSource _tokens;
  final Dio _retryDio;

  static const _header = 'Authorization';

  static String _bearer(String token) => 'Bearer $token';

  /// [body] for the repeat: sending a form uses it up.
  static Object? _sentAgain(Object? body) =>
      body is FormData ? body.clone() : body;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final token = await _tokens.accessToken();
      if (token != null) {
        options.headers[_header] = _bearer(token);
      }
    } on AuthTokenUnavailable catch (error) {
      handler.reject(
        DioException.connectionError(
          requestOptions: options,
          reason: 'no token to send: $error',
          error: error,
        ),
      );
      return;
    } on Object catch (error, st) {
      // The token store failed (e.g. the keystore). Fail this request rather
      // than leave it, and the queue behind it, waiting forever.
      logger.e('[Auth] reading the token failed', error: error, stackTrace: st);
      handler.reject(
        DioException(requestOptions: options, error: error, stackTrace: st),
      );
      return;
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    final request = err.requestOptions;
    try {
      var token = await _tokens.accessToken();
      // Same token as the refused request: nobody refreshed it yet.
      if (token == null || _bearer(token) == request.headers[_header]) {
        token = await _tokens.refreshAccessToken();
      }
      if (token == null) {
        handler.next(err);
        return;
      }
      final response = await _retryDio.fetch<dynamic>(
        request.copyWith(
          headers: {...request.headers, _header: _bearer(token)},
          data: _sentAgain(request.data),
        ),
      );
      handler.resolve(response);
    } on DioException catch (repeatError) {
      // The repeat failed on its own (a second 401 included): no more tries.
      handler.next(repeatError);
    } on Object catch (error, st) {
      // The refresh threw, or the request could not be sent again (the body
      // is a stream). The caller gets the 401 it had.
      logger.e('[Auth] refresh or repeat failed', error: error, stackTrace: st);
      handler.next(err);
    }
  }
}
