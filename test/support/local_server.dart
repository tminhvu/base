import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A real HTTP server on this machine, so a test runs the real client: real
/// sockets, real headers, real JSON decoding, real timeouts.
class LocalServer {
  LocalServer._(this._server);

  final HttpServer _server;

  /// Answers every request. Change it inside a test.
  Future<void> Function(HttpRequest request) handler = (request) async {
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  };

  /// Every request that arrived, as `METHOD /path`.
  final List<String> requests = [];

  String get baseUrl => 'http://${_server.address.address}:${_server.port}';

  static Future<LocalServer> start() async {
    // flutter_test replaces the HTTP client only for widget tests; make sure
    // this one is the real one.
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final local = LocalServer._(server);
    server.listen((request) {
      local.requests.add('${request.method} ${request.uri.path}');
      unawaited(local.handler(request));
    });
    return local;
  }

  Future<void> stop() => _server.close(force: true);
}

/// Writes [body] as JSON with [status] and ends the response.
Future<void> respondJson(
  HttpRequest request,
  Object? body, {
  int status = HttpStatus.ok,
}) async {
  request.response
    ..statusCode = status
    ..headers.contentType = ContentType.json
    ..write(jsonEncode(body));
  await request.response.close();
}
