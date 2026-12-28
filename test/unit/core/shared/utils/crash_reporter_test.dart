import 'dart:async';
import 'dart:io';

import 'package:base_app/core/shared/utils/crash_reporter.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final options = RequestOptions(path: '/x');

  test('transient network / IO errors are recoverable', () {
    expect(isRecoverableError(const SocketException('x')), isTrue);
    expect(isRecoverableError(TimeoutException('x')), isTrue);
    expect(
      isRecoverableError(
        DioException.connectionError(requestOptions: options, reason: 'x'),
      ),
      isTrue,
    );
    expect(
      isRecoverableError(PlatformException(code: 'network_error')),
      isTrue,
    );
  });

  test('bugs and server errors stay fatal', () {
    expect(isRecoverableError(StateError('x')), isFalse);
    expect(
      isRecoverableError(
        DioException.badResponse(
          statusCode: 500,
          requestOptions: options,
          response: Response<dynamic>(requestOptions: options),
        ),
      ),
      isFalse,
    );
  });

  test('reportZoneError is a no-op without Firebase', () {
    expect(
      () => reportZoneError(StateError('x'), StackTrace.current),
      returnsNormally,
    );
  });
}
