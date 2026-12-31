// lib/data/sources/auth_token_source.dart

/// Where [AuthInterceptor] gets the access token. A contract because an app
/// can have its own storage and its own refresh endpoint. The base has two:
/// `FirebaseTokenSource`, and `DevServerTokenSource` for the dev server.
///
/// An implementation of its own keeps its tokens in `flutter_secure_storage`, and makes
/// the refresh call on a Dio WITHOUT [AuthInterceptor]: a refresh that
/// answers 401 on the same Dio would wait for the error handler that is
/// waiting for it.
abstract class AuthTokenSource {
  /// The access token to send, or null when nobody is signed in.
  ///
  /// Throws an [AuthTokenUnavailable] when there is someone, and their token
  /// can't be had right now.
  Future<String?> accessToken();

  /// Gets a new access token after the server refused the current one, and
  /// stores it so [accessToken] returns it from now on. Null when the session
  /// is over (the refresh token expired too): sign the user out before
  /// returning. Throws as [accessToken] does.
  Future<String?> refreshAccessToken();
}

/// The token could not be had, most often for want of a connection to the
/// service that gives it. The request then fails as one without a connection.
class AuthTokenUnavailable implements Exception {
  const AuthTokenUnavailable(this.cause);

  final Object cause;

  @override
  String toString() => 'AuthTokenUnavailable($cause)';
}
