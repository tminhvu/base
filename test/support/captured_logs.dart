import 'dart:async';

import 'package:logger/logger.dart';

/// Every line the app's logger got while [body] ran, as text.
Future<List<String>> captureLogs(FutureOr<void> Function() body) async {
  final messages = <String>[];
  void listener(LogEvent event) => messages.add('${event.message}');
  Logger.addLogListener(listener);
  try {
    await body();
  } finally {
    Logger.removeLogListener(listener);
  }
  return messages;
}
