// lib/data/sources/dev_server_token_source.dart

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/record_id.dart';
import 'auth_token_source.dart';

/// The address of the dev server (`tool/dev_server/`), which its start script
/// gives the build. Empty without it, and never read by a prod build.
const String devServerAddress = String.fromEnvironment('DEV_SERVER_URL');

/// Who the app was started as (`run_app.sh --as lan`). Empty for a user of this
/// installed app's own.
const String devServerUser = String.fromEnvironment('DEV_SERVER_USER');

/// A pretend sign-in, for the dev server only: a user by name, or, without one,
/// one of this installed app's own, the same at every launch.
class DevServerTokenSource implements AuthTokenSource {
  DevServerTokenSource({
    required FlutterSecureStorage storage,
    String user = devServerUser,
    String Function() newId = newRecordId,
  }) : _storage = storage,
       _user = user,
       _newId = newId;

  static const String _key = 'dev_server_user';

  final FlutterSecureStorage _storage;
  final String _user;
  final String Function() _newId;

  /// Shared by the first requests, so they do not each make a user.
  Future<String>? _kept;

  @override
  Future<String?> accessToken() async {
    if (_user.isNotEmpty) return 'dev-$_user';
    try {
      return 'dev-${await (_kept ??= _readOrMake())}';
    } on PlatformException catch (error, stackTrace) {
      _kept = null;
      Error.throwWithStackTrace(AuthTokenUnavailable(error.code), stackTrace);
    }
  }

  /// It never runs out.
  @override
  Future<String?> refreshAccessToken() => accessToken();

  Future<String> _readOrMake() async {
    final kept = await _storage.read(key: _key);
    if (kept != null) return kept;
    final made = _newId();
    await _storage.write(key: _key, value: made);
    return made;
  }
}
