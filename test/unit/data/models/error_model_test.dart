import 'package:base_app/data/models/base_response_model/error_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a NestJS-style body with statusCode and a string label', () {
    final model = ErrorModel.fromJson(const {
      'statusCode': 404,
      'error': 'Not Found',
      'message': 'Series not found',
    });

    expect(model.statusCode, 404);
    expect(model.error, 'Not Found');
    expect(model.message, 'Series not found');
  });

  test('reads the code of the app’s own backend', () {
    final model = ErrorModel.fromJson(const {
      'code': 'notFound',
      'message': 'No such item',
    });

    expect(model.code, 'notFound');
    expect(model.message, 'No such item');
  });

  test('a code that is a number names nothing', () {
    expect(ErrorModel.fromJson(const {'code': 1001}).code, isNull);
  });

  test('still reads a `status` key', () {
    expect(ErrorModel.fromJson(const {'status': 422}).statusCode, 422);
  });

  test('prefers statusCode when both keys are present', () {
    expect(
      ErrorModel.fromJson(const {'statusCode': 409, 'status': 500}).statusCode,
      409,
    );
  });

  test('joins a list message', () {
    final model = ErrorModel.fromJson(const {
      'message': ['drmKek should not be empty', 'unionInfo too long'],
    });

    expect(model.message, 'drmKek should not be empty; unionInfo too long');
  });

  test('throws on a non-string message so the caller reports ParseFailure', () {
    expect(
      () => ErrorModel.fromJson(const {'message': 123}),
      throwsA(isA<TypeError>()),
    );
  });
}
