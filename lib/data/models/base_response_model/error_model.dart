// lib/data/models/base_response_model/error_model.dart
//
// The body of an error answer: the `{ code, message }` of the app's own
// backend (`Error` in `api.openapi.yaml`), or another backend's
// `{ status, error, message }`, as a typed, comparable value object. Used by [BaseRepository]
// when translating Dio errors into [Failure]s.
import 'package:equatable/equatable.dart';

class ErrorModel extends Equatable {
  const ErrorModel({this.statusCode, this.code, this.error, this.message});

  /// Throws a `TypeError` when a field has an unexpected type —
  /// [BaseRepository] catches that and reports a `ParseFailure`.
  factory ErrorModel.fromJson(Map<String, dynamic> map) {
    return ErrorModel(
      // NestJS-style backends name it `statusCode`.
      statusCode: (map['statusCode'] ?? map['status']) as int?,
      // Some backends have a number there, which names nothing.
      code: switch (map['code']) {
        final String code => code,
        _ => null,
      },
      error: map['error'] as String?,
      message: _parseMessage(map['message']),
    );
  }

  /// `message` is a string, or — for validation errors on NestJS-style
  /// backends — a list of strings, which is joined into one message.
  static String? _parseMessage(Object? raw) => switch (raw) {
    final List<dynamic> messages => messages.cast<String>().join('; '),
    _ => raw as String?,
  };

  final int? statusCode;

  /// A stable name for the cause (e.g. `notFound`), for the app to tell cases
  /// of one status apart by.
  final String? code;

  /// Short label for the kind of error (e.g. `Bad Request`).
  final String? error;

  /// Human-readable detail; a list from the backend arrives joined with
  /// `; `.
  final String? message;

  @override
  List<Object?> get props => [statusCode, code, error, message];

  /// Writes the status as `status`, whichever key the payload used.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'status': statusCode,
    'code': code,
    'error': error,
    'message': message,
  };
}
