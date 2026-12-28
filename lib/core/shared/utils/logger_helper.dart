import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// App-wide logger. Prints in debug builds only (see [MyFilter]).
final logger = MyLogger.instance;

class MyLogger extends Logger {
  MyLogger._()
    : super(
        filter: MyFilter(),
        // Logger's native PrettyPrinter (box border kept). `methodCount: 0`
        // drops the caller-frame stack on normal logs (an explicit stackTrace
        // on logger.e is still printed). Each log() call = one box, so callers
        // pass a single multi-line message to keep related lines together.
        printer: PrettyPrinter(methodCount: 0),
      );

  /// The one shared logger.
  static final MyLogger instance = MyLogger._();
}

/// Debug-only: release builds log nothing.
class MyFilter extends LogFilter {
  @override
  bool shouldLog(LogEvent event) {
    return kDebugMode;
  }
}
