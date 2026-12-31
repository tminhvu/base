import 'dart:io';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/result.dart';
import 'package:base_app/data/repositories/repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

class _Repo extends BaseRepository {
  const _Repo();
}

DioException _badResponse(int status, Object? body) {
  final options = RequestOptions(path: '/x');
  return DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response: Response<dynamic>(
      requestOptions: options,
      statusCode: status,
      data: body,
    ),
  );
}

void main() {
  const repo = _Repo();

  Future<Failure> failureOf(Object error) async {
    final result = await repo.request<int>(
      () async => Error.throwWithStackTrace(error, StackTrace.current),
    );
    return result.failureOrNull!;
  }

  test('success is wrapped in Ok', () async {
    final result = await repo.request(() async => 42);
    expect(result, const Ok(42));
  });

  test('server message from the error body is preserved', () async {
    final failure = await failureOf(
      _badResponse(422, {'status': 422, 'message': 'Email already taken'}),
    );
    expect(failure, isA<ServerFailure>());
    expect(failure.message, 'Email already taken');
    expect((failure as ServerFailure).statusCode, 422);
  });

  test('nested `error` object is unwrapped', () async {
    final failure = await failureOf(
      _badResponse(400, {
        'error': {'message': 'Bad input'},
      }),
    );
    expect(failure.message, 'Bad input');
  });

  test('`error` as a string label keeps the top-level message', () async {
    final failure = await failureOf(
      _badResponse(404, {
        'statusCode': 404,
        'error': 'Not Found',
        'message': 'Series not found',
      }),
    );
    expect(failure, isA<ServerFailure>());
    expect(failure.message, 'Series not found');
    expect((failure as ServerFailure).statusCode, 404);
    expect(failure.errorCode, 'Not Found');
  });

  test('the code of the body tells cases of one status apart', () async {
    for (final status in [400, 401, 404, 409, 429, 500, 503]) {
      final failure = await failureOf(
        _badResponse(status, {'code': 'someCase', 'message': 'Why'}),
      );
      expect(failure.errorCode, 'someCase', reason: '$status');
      expect((failure as ServerFailure).statusCode, status);
    }
  });

  test('401 maps to UnauthorizedFailure', () async {
    final failure = await failureOf(
      _badResponse(401, {'message': 'Token expired'}),
    );
    expect(failure, isA<UnauthorizedFailure>());
    expect(failure.message, 'Token expired');
  });

  test('500 / 503 map to typed server failures', () async {
    expect(
      (await failureOf(_badResponse(500, null))).errorCode,
      'internalServerError',
    );
    expect(
      (await failureOf(_badResponse(503, null))).errorCode,
      'serverMaintenance',
    );
  });

  test('map body with the wrong shape is a ParseFailure', () async {
    final failure = await failureOf(_badResponse(400, {'message': 123}));
    expect(failure, isA<ParseFailure>());
  });

  test('what was in it is not told, as it can be the user’s words', () async {
    final failure = await failureOf(
      _badResponse(400, {
        'message': 123,
        'sent': {'note': 'my boss is so mean'},
      }),
    );
    expect(failure.message, contains('message, sent'));
    expect('$failure', isNot(contains('boss')));
  });

  test('neither is what a failing answer was about', () async {
    for (final error in <Object>[
      ArgumentError.value('my boss is so mean', 'note', 'Too long'),
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        error: ArgumentError.value('my boss is so mean', 'note', 'Too long'),
      ),
      CheckedFromJsonException(
        {'note': 'my boss is so mean'},
        'note',
        'NoteModel',
        null,
      ),
    ]) {
      expect('${await failureOf(error)}', isNot(contains('boss')));
    }
  });

  test('plain string body becomes the message', () async {
    final failure = await failureOf(_badResponse(404, 'Not found'));
    expect(failure.message, 'Not found');
  });

  test('timeouts and socket errors are NetworkFailure', () async {
    final options = RequestOptions(path: '/x');
    expect(
      await failureOf(
        DioException.connectionTimeout(
          timeout: const Duration(seconds: 1),
          requestOptions: options,
        ),
      ),
      isA<NetworkFailure>(),
    );
    expect(
      await failureOf(
        DioException(
          requestOptions: options,
          error: const SocketException('down'),
        ),
      ),
      isA<NetworkFailure>(),
    );
  });

  test('cancel maps to CancelledFailure', () async {
    final failure = await failureOf(
      DioException.requestCancelled(
        requestOptions: RequestOptions(path: '/x'),
        reason: 'user left',
      ),
    );
    expect(failure, isA<CancelledFailure>());
  });

  test(
    'checked JSON error maps to ParseFailure naming class and key',
    () async {
      final failure = await failureOf(
        CheckedFromJsonException(
          {'name': null},
          'name',
          'ProfileModel',
          'Required key missing',
        ),
      );
      expect(failure, isA<ParseFailure>());
      expect(failure.message, 'ProfileModel.name: Required key missing');
    },
  );

  test('decode TypeError maps to ParseFailure', () async {
    final result = await repo.request<int>(() async {
      const Object raw = 'not an int';
      return raw as int;
    });
    expect(result.failureOrNull, isA<ParseFailure>());
  });
}
