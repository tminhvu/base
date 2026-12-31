import 'package:base_app/data/sources/auth_token_source.dart';
import 'package:base_app/data/sources/firebase_token_source.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

void main() {
  late _MockAuth auth;
  late _MockUser user;
  late int guests;

  setUp(() {
    auth = _MockAuth();
    user = _MockUser();
    guests = 0;
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => user.getIdToken()).thenAnswer((_) async => 'kept');
    when(() => user.getIdToken(true)).thenAnswer((_) async => 'new');
  });

  FirebaseTokenSource source({bool isReady = true, bool canSignIn = true}) =>
      FirebaseTokenSource(
        isFirebaseReady: () => isReady,
        auth: () => auth,
        signInGuest: () async {
          guests++;
          if (canSignIn) when(() => auth.currentUser).thenReturn(user);
          return canSignIn;
        },
      );

  test('the user’s own token is sent, and a new one after a 401', () async {
    expect(await source().accessToken(), 'kept');
    expect(await source().refreshAccessToken(), 'new');
    expect(guests, 0);
  });

  test('without a user a guest is signed in first', () async {
    when(() => auth.currentUser).thenReturn(null);

    expect(await source().accessToken(), 'kept');
    expect(guests, 1);
  });

  test('no guest and no answer of Firebase are no token for now', () async {
    when(
      () => user.getIdToken(),
    ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));
    await expectLater(
      source().accessToken(),
      throwsA(isA<AuthTokenUnavailable>()),
    );

    when(() => auth.currentUser).thenReturn(null);
    await expectLater(
      source(canSignIn: false).accessToken(),
      throwsA(isA<AuthTokenUnavailable>()),
    );
  });

  test('a session that is over signs the user out', () async {
    when(
      () => user.getIdToken(true),
    ).thenThrow(FirebaseAuthException(code: 'user-disabled'));

    expect(await source().refreshAccessToken(), isNull);
    verify(() => auth.signOut()).called(1);
  });

  test('before Firebase is ready it is not touched', () async {
    expect(await source(isReady: false).accessToken(), isNull);
    verifyNever(() => auth.currentUser);
  });
}
