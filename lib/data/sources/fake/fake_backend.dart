// lib/data/sources/fake/fake_backend.dart
//
// A fake server inside the app, so a screen can be built and shown in every
// state before its backend exists. It replaces the network under Dio, so
// the real API client, repositories and cubits run unchanged.
//
// On in the dev flavor with `--dart-define=FAKE_API=true` (see
// `lib/app/di/di.dart`). Each feature registers the answers of its own
// endpoints. A developer menu changes [FakeBackend.config] to make every
// answer slow or to make it fail in one chosen way.

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// True when the app was built with `--dart-define=FAKE_API=true`.
const bool fakeApiRequested = bool.fromEnvironment('FAKE_API');

/// One way every fake answer can fail, named after what the app then sees.
enum FakeFailure {
  /// No connection → `NetworkFailure`.
  offline,

  /// The request timed out → `NetworkFailure`.
  timeout,

  /// The server broke (500) → `ServerFailure`.
  server,

  /// The session is over (401) → `UnauthorizedFailure`.
  unauthorized,

  /// The answer has the wrong shape → `ParseFailure`.
  badData,
}

/// How the fake server behaves now.
@immutable
class FakeBackendConfig {
  const FakeBackendConfig({
    this.delay = const Duration(milliseconds: 400),
    this.failure,
  });

  /// Wait before every answer, so loading states can be seen.
  final Duration delay;

  /// When set, every request fails this way.
  final FakeFailure? failure;
}

/// Builds the JSON body of one endpoint from the request.
typedef FakeAnswer = Object? Function(RequestOptions request);

class FakeBackend implements HttpClientAdapter {
  FakeBackend({FakeBackendConfig config = const FakeBackendConfig()})
    : config = ValueNotifier(config);

  /// Change the value to change the behaviour of the next request.
  final ValueNotifier<FakeBackendConfig> config;

  final Map<String, FakeAnswer> _answers = {};

  /// The endpoints answered, each as `METHOD /path`.
  Iterable<String> get endpoints => _answers.keys;

  /// Registers the answer of `method path`, e.g. `on('GET', '/items', …)`.
  /// [path] is the endpoint's path as written in the API client.
  void on(String method, String path, FakeAnswer answer) {
    _answers['${method.toUpperCase()} $path'] = answer;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final now = config.value;
    await Future<void>.delayed(now.delay);

    switch (now.failure) {
      case FakeFailure.offline:
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'fake backend: offline',
        );
      case FakeFailure.timeout:
        throw DioException.connectionTimeout(
          timeout: now.delay,
          requestOptions: options,
        );
      case FakeFailure.server:
        return _json({
          'code': 'fakeServer',
          'message': 'fake backend: server error',
        }, 500);
      case FakeFailure.unauthorized:
        return _json({
          'code': 'tokenInvalid',
          'message': 'fake backend: session over',
        }, 401);
      case FakeFailure.badData:
        return _json({'fake': 'an answer of the wrong shape'}, 200);
      case null:
        break;
    }

    final answer = _answers['${options.method.toUpperCase()} ${options.path}'];
    if (answer == null) {
      return _json({
        'code': 'notFound',
        'message':
            'fake backend: no answer for '
            '${options.method} ${options.path}',
      }, 404);
    }
    return _json(answer(options), 200);
  }

  @override
  void close({bool force = false}) {}

  static ResponseBody _json(Object? body, int status) {
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
