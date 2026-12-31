// lib/data/sources/app_build_interceptor.dart
//
// Says which build of the app is asking, so the backend can turn away one
// that is too old.

import 'package:dio/dio.dart';

class AppBuildInterceptor extends Interceptor {
  AppBuildInterceptor({
    required String platform,
    required Future<int?> Function() readBuildNumber,
  }) : _platform = platform,
       _readBuildNumber = readBuildNumber;

  static const String buildHeader = 'X-App-Build';
  static const String platformHeader = 'X-App-Platform';

  final String _platform;
  final Future<int?> Function() _readBuildNumber;

  /// Read once: it stays the same for as long as the app runs.
  late final Future<int?> _buildNumber = _readBuildNumber();

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final buildNumber = await _buildNumber;
    options.headers[platformHeader] = _platform;
    if (buildNumber != null) options.headers[buildHeader] = '$buildNumber';
    handler.next(options);
  }
}
