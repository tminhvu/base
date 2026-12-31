// The dev server (`tool/dev_server`) run for a test: on a free port, with
// nothing kept.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

/// Why the tests over the server can't run here; null when they can.
String? get devServerSkip =>
    Directory('tool/dev_server/node_modules').existsSync()
    ? null
    : 'Run `npm install` in tool/dev_server first';

class DevServer {
  DevServer._(this._process, this.url);

  final Process _process;
  final String url;

  static Future<DevServer> start() async {
    // flutter_test's own client answers 400 to all.
    HttpOverrides.global = null;
    final process = await Process.start('node', [
      'tool/dev_server/src/main.js',
      '--fresh',
      '--port',
      '0',
    ]);
    final problem = process.stderr.transform(utf8.decoder).join();
    final url = Completer<String>();
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final found = RegExp(r'For the app\s+(\S+)').firstMatch(line);
            if (found != null && !url.isCompleted) url.complete(found[1]);
          },
          onDone: () async {
            if (!url.isCompleted) url.completeError(await problem);
          },
        );
    return DevServer._(process, await url.future);
  }

  Future<void> stop() async {
    _process.kill();
    await _process.exitCode;
  }

  /// Makes [operationId] fail with [code], or answer as usual without one, as
  /// the server's control page does.
  Future<void> fail(String operationId, {String? code}) => Dio().post<void>(
    '$url/control/fault',
    data: {'operationId': operationId, 'code': code, 'delaySeconds': 0},
  );
}
