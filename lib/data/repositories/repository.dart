// lib/data/repositories/repository.dart
//
// Generic networking infrastructure. Every concrete repository implementation
// extends [BaseRepository] and wraps its remote calls in [request] so errors
// come back as a typed [Failure] inside a [Result] — raw [DioException]s never
// leak into the domain / presentation layers, and nothing throws across the
// layer boundary.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../core/exceptions/error_text.dart';
import '../../core/exceptions/failure.dart';
import '../../core/exceptions/result.dart';
import '../../core/shared/utils/logger_helper.dart';
import '../models/base_response_model/error_model.dart';

abstract class BaseRepository {
  const BaseRepository();

  /// Runs [call] and wraps its outcome:
  /// - value → [Ok]
  /// - [DioException] → [Err] with a failure from [mapDioException]
  /// - shape mismatch while decoding (`CheckedFromJsonException` from
  ///   `checked: true` models — names the class and key — or `TypeError` /
  ///   `FormatException`) → [Err] with [ParseFailure]
  /// - anything else → [Err] with [UnknownFailure]
  ///
  /// Cancellation maps to [CancelledFailure] — callers should drop it
  /// silently (`logFailure` already ignores it).
  Future<Result<T>> request<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on DioException catch (error, st) {
      return Err(mapDioException(error, st));
    } on CheckedFromJsonException catch (error, st) {
      // From models annotated `@JsonSerializable(checked: true)`: names the
      // class and JSON key that didn't match, e.g. after a backend change.
      logger.e('[BaseRepository] parse error', error: error, stackTrace: st);
      return Err(
        ParseFailure(
          describeCheckedFromJsonException(error),
          stackTrace: error.innerStack ?? st,
        ),
      );
    } on FormatException catch (error, st) {
      logger.e('[BaseRepository] parse error', error: error, stackTrace: st);
      return Err(ParseFailure(error.message, stackTrace: st));
    } on TypeError catch (error, st) {
      // A model's fromJson hit an unexpected shape.
      logger.e('[BaseRepository] parse error', error: error, stackTrace: st);
      return Err(ParseFailure(error.toString(), stackTrace: st));
    } on Object catch (error, st) {
      logger.e('[BaseRepository] unknown error', error: error, stackTrace: st);
      return Err(UnknownFailure(errorText(error), stackTrace: st));
    }
  }

  /// Translates a [DioException] into the matching [Failure].
  Failure mapDioException(DioException error, StackTrace st) {
    switch (error.type) {
      case DioExceptionType.cancel:
        return const CancelledFailure();
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return NetworkFailure(
          error.message ?? 'Request timed out',
          errorCode: 'timeout',
          stackTrace: st,
        );
      case DioExceptionType.connectionError:
        return NetworkFailure(
          error.message ?? 'Connection error',
          errorCode: 'connectionError',
          stackTrace: st,
        );
      case DioExceptionType.badCertificate:
        return ServerFailure(
          'Bad certificate',
          errorCode: 'badCertificate',
          stackTrace: st,
        );
      case DioExceptionType.badResponse:
        return _mapBadResponse(error.response, st);
      case DioExceptionType.unknown:
        if (error.error is SocketException) {
          return NetworkFailure(
            error.message ?? 'No internet connection',
            errorCode: 'socket',
            stackTrace: st,
          );
        }
        return UnknownFailure(
          error.message ??
              switch (error.error) {
                final Object cause => errorText(cause),
                null => 'Unknown error',
              },
          stackTrace: st,
        );
    }
  }

  Failure _mapBadResponse(Response<dynamic>? response, StackTrace st) {
    final statusCode = response?.statusCode;
    final body = response?.data;
    ErrorModel? model() =>
        body is Map<String, dynamic> ? _tryParseError(body) : null;
    switch (statusCode) {
      case 401:
        final error = model();
        return UnauthorizedFailure(
          error?.message ?? 'Unauthorized',
          errorCode: error?.code,
          stackTrace: st,
        );
      case 500:
      case 502:
        return ServerFailure(
          'Internal server error',
          statusCode: statusCode,
          errorCode: model()?.code ?? 'internalServerError',
          stackTrace: st,
        );
      case 503:
        return ServerFailure(
          'Server maintenance',
          statusCode: statusCode,
          errorCode: model()?.code ?? 'serverMaintenance',
          stackTrace: st,
        );
      default:
        return _mapDefaultError(body, statusCode, st);
    }
  }

  Failure _mapDefaultError(dynamic body, int? statusCode, StackTrace st) {
    if (body is Map<String, dynamic>) {
      // Unwrap only a nested error OBJECT (`{"error": {"message": ...}}`).
      // NestJS-style bodies use `error` as a string label next to the real
      // message (`{"error": "Not Found", "message": ...}`) — parse those
      // as-is, or every such error would become a ParseFailure.
      final nested = body['error'];
      final errorData = nested is Map<String, dynamic> ? nested : body;
      final model = _tryParseError(errorData);
      if (model == null) {
        // The body IS a Map but doesn't match ErrorModel's shape. Only its
        // fields are named: what is in them can be the user's own words, and
        // this goes to Crashlytics.
        return ParseFailure(
          'The error body of a $statusCode has another shape. It has: '
          '${body.keys.join(', ')}',
          stackTrace: st,
        );
      }
      return ServerFailure(
        model.message ?? model.error ?? 'Request failed',
        statusCode: model.statusCode ?? statusCode,
        errorCode: model.code ?? model.error,
        stackTrace: st,
      );
    }
    if (body is String && body.isNotEmpty) {
      return ServerFailure(body, statusCode: statusCode, stackTrace: st);
    }
    return ServerFailure(
      'Request failed',
      statusCode: statusCode,
      errorCode: 'unknown',
      stackTrace: st,
    );
  }

  ErrorModel? _tryParseError(Map<String, dynamic> json) {
    try {
      return ErrorModel.fromJson(json);
    } on Object catch (e, st) {
      // `on Object` is deliberate: a shape mismatch surfaces as a TypeError
      // (Error), not only an Exception.
      logger.e('Failed to parse error response', error: e, stackTrace: st);
      return null;
    }
  }
}

/// One readable line for a checked JSON parse failure:
/// `ProfileModel.name: type 'Null' is not a subtype of type 'String'`.
String describeCheckedFromJsonException(CheckedFromJsonException error) {
  final location = [error.className ?? 'unknown model', ?error.key].join('.');
  final cause = switch (error.innerError) {
    final inner? => errorText(inner),
    null => error.message ?? 'invalid value',
  };
  return '$location: $cause';
}
