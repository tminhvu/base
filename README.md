# Base App

A **UI-free** Flutter foundation (Android + iOS) used as a template for new
apps. Includes boot/flavors, DI, routing, error handling, networking, storage,
Firebase, notifications, remote config, connectivity — plus the shared Claude
Code setup (`CLAUDE.md`, `.claude/`).

## Requirements

- Flutter **3.50.x** (pinned in `pubspec.yaml` — other versions fail `pub get`) / Dart 3.11+
- Git Bash (Windows) for the Claude Code hooks
- macOS + Xcode + CocoaPods for iOS builds (plugins come as Swift packages;
  CocoaPods is the fallback — see `ios/README-firebase.md`)

## Create a new app from the template

```bash
git clone https://github.com/tminhvu/base.git my_app && cd my_app
rm -rf .git && git init

dart run tool/rename_app.dart \
  --package my_app \
  --name "My App" \
  --android-id com.company.myapp \
  --ios-id com.company.myapp \
  --rc-prefix app123_

flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

Then:

1. **Firebase** — create two projects (dev, prod) and drop in the config files:
   - `android/app/src/dev/google-services.json` (package `<id>.dev`)
   - `android/app/src/prod/google-services.json`
   - `ios/config/dev/GoogleService-Info.plist`
   - `ios/config/prod/GoogleService-Info.plist`

   Builds fail until all of them exist. iOS details: `ios/README-firebase.md`.
2. Run `dart run tool/doctor.dart`. It lists what is still the template's:
   placeholder URLs, the Remote Config prefix, debug signing, missing Firebase
   files, each `TODO(human)` value and the sample feature. The app is ready
   when it prints nothing.
3. Add the first feature with `dart run tool/new_feature.dart <name>`. It
   writes the feature in the sample's shape, with its test, endpoint and DI
   lines. Then delete the sample feature; the list of what to delete is in
   `lib/features/sample/domain/sample_repository.dart`.
4. Run: `flutter run --flavor dev`.

## Architecture

| Concern | Choice |
|---|---|
| State | Cubit (`BaseCubit` / `BaseState`) |
| DI | get_it (`lib/app/di/di.dart`) |
| Routing | auto_route |
| Errors | `Result<T>` + `Failure` — repositories never throw; `showFailure` shows the localized text of the failure's kind |
| HTTP | dio + retrofit (`DioFactory`, `BaseRepository`); opt-in `AuthInterceptor` for a login with a refresh token |
| Storage | shared_preferences · flutter_secure_storage · drift |
| Codegen | build_runner — routes, JSON, freezed, retrofit, drift, flutter_gen assets/fonts |
| l10n | ARB files in `lib/l10n/` → `flutter gen-l10n` |
| Firebase | core, crashlytics, analytics, remote config, messaging, firestore, auth |
| Notifications | flutter_local_notifications + FCM |

Patterns in detail: `.claude/rules/dart/patterns.md`.

## Common commands

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
dart analyze
flutter test
flutter run --flavor dev
flutter build apk --flavor prod -t lib/main_prod.dart
```

## Tests

Every test that needs no screen is in the repo, and a change comes with its
tests:

- `test/unit/` — logic alone, in the shape of `lib/`.
- `test/integration/` — real parts together: the API client against a real
  HTTP server on your machine, token refresh over HTTP, the database on a real
  SQLite engine, and the app's dependency graph on the fake backend.
- `test/unit/architecture/layering_test.dart` fails when a layer imports one
  it must not.

No test renders a widget or needs a device. Check a UI flow by driving an
emulator or a device.

There is no CI: the checks run on your machine. `.githooks/pre-push` runs the
format check, `dart analyze` and `flutter test` before each push. Turn it on
one time in each clone:

```bash
git config core.hooksPath .githooks
```

A debug build prints the time of each boot step as `[boot] …` in the console.

## Build a screen before its backend exists

The dev flavor can run on a fake server that is inside the app:

```bash
flutter run --flavor dev --dart-define=FAKE_API=true
```

Each feature registers the answers of its endpoints in
`features/<name>/data/<name>_fakes.dart`. To see the loading and failure
states, change `getIt<FakeBackend>().config` from a developer menu: a longer
`delay`, or one `FakeFailure` (offline, timeout, server, unauthorized, bad
data) that every request then gets.

## Before a release

- **16 KB pages (Android).** Google Play refuses an update whose 64-bit native
  libraries are not built for 16 KB memory pages. Check the built APK:
  `dart run tool/check_page_size.dart <path/to/app.apk>`.
- **Large screens (Android 16).** The app targets API 36. There, Android
  ignores a portrait lock on screens of 600dp or more, and draws the app edge
  to edge. Check each screen rotated on a tablet or a foldable emulator.
- **Privacy manifest (iOS).** `ios/Runner/PrivacyInfo.xcprivacy` covers the
  app's own code. Review it when the app adds ads or collects data itself.
- **Dependencies.** One time each month, run `flutter pub outdated` and take
  the updates that stay inside the pinned Flutter version.

## Check Crashlytics and Analytics

Do this check one time for each app, before its first release. Use a release
build, because a debug build sends no crashes
(`setCrashlyticsCollectionEnabled(!kDebugMode)` in `lib/app/app_config.dart`).

**Step 1.** Add a temporary button to a screen of the app:

```dart
TextButton(
  onPressed: () => throw Exception('Crashlytics test'),
  child: const Text('Throw test exception'),
)
```

**Step 2.** Turn on Analytics debug mode for the test phone. It stays on until
you turn it off.

- Android: `adb shell setprop debug.firebase.analytics.app <android-id>.dev`
- iOS: in Xcode, edit the `dev` scheme and add `-FIRDebugEnabled` to
  "Arguments Passed On Launch".

**Step 3.** Run a release build of the `dev` flavor:
`flutter run --release --flavor dev`. On iOS, run the `dev` scheme from Xcode,
so that the launch argument applies.

**Step 4.** Open some screens, then push the button.

**Step 5.** Open the Firebase console of the dev project.

- **Analytics > DebugView** shows the events almost immediately.
- **DevOps & Engagement > Crashlytics** shows the test crash. If it is not
  there after five minutes, turn on Crashlytics debug logging
  (<https://firebase.google.com/docs/crashlytics/flutter/test-implementation>).

**Step 6.** Remove the button and turn debug mode off:
`adb shell setprop debug.firebase.analytics.app .none.` on Android,
`-FIRDebugDisabled` in place of `-FIRDebugEnabled` on iOS.

Crashlytics gets the files it needs for readable stack traces from the build:

- Android: the Crashlytics Gradle plugin uploads the R8 mapping file in each
  release build.
- iOS: the "Firebase Crashlytics: upload dSYMs" build phase runs in each
  Release and Profile build (`ios/README-firebase.md`).
- Dart: no upload is necessary, because builds do not use `--obfuscate` or
  `--split-debug-info`. An app that adds them must run
  `firebase crashlytics:symbols:upload --app=<FIREBASE_APP_ID> <folder>` after
  each Android release build. `<folder>` is the `--split-debug-info` folder,
  and `<FIREBASE_APP_ID>` is `mobilesdk_app_id` in `google-services.json`.

Crashlytics breadcrumb logs need Google Analytics enabled in the Firebase
project.

## Manual steps (outside the repo)

- iOS: enable Push Notifications, upload the APNs key to Firebase, run
  `pod install`.
- Android: create a keystore + `android/key.properties` (gitignored) and set
  up the release `signingConfig`.
- Firebase Console: enable Anonymous Auth (if writing to Firestore), create the
  Firestore database + rules, seed Remote Config keys per flavor × platform.
- Firebase Console → App Check: register the Android app (Play Integrity) and
  the iOS app (App Attest), in the dev and the prod project. Register the
  debug token that a debug build prints. Then turn enforcement on for
  Firestore and Auth. Until then Firebase accepts requests without a token.
- Xcode → Runner → Signing & Capabilities: add **App Attest**.
