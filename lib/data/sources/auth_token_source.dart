// lib/data/sources/auth_token_source.dart

/// Where [AuthInterceptor] gets the access token. A contract because each
/// app has its own storage and its own refresh endpoint; the base ships no
/// implementation.
///
/// An implementation keeps its tokens in `flutter_secure_storage`, and makes
/// the refresh call on a Dio WITHOUT [AuthInterceptor]: a refresh that
/// answers 401 on the same Dio would wait for the error handler that is
/// waiting for it.
abstract class AuthTokenSource {
  /// The access token to send, or null when nobody is signed in.
  Future<String?> accessToken();

  /// Gets a new access token after the server refused the current one, and
  /// stores it so [accessToken] returns it from now on. Null when the session
  /// is over (the refresh token expired too): sign the user out before
  /// returning.
  Future<String?> refreshAccessToken();
}
