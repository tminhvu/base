# iOS — flavors & Firebase wiring

## Build configurations

The Runner project has 9 build configurations: the default `Debug` /
`Profile` / `Release` plus six flavor variants `Debug-dev` / `Debug-prod` /
`Profile-dev` / `Profile-prod` / `Release-dev` / `Release-prod`, each bound to
the matching `ios/Flutter/<Mode>-<flavor>.xcconfig` (entry point, bundle id,
display name). Shared schemes `dev` and `prod` point at them.

Run with `flutter run --flavor dev -t lib/main_dev.dart` (or `prod`); the Flutter tool maps mode +
flavor to `Debug-dev` / `Release-prod` / … Building a plain `Debug` / `Release`
deliberately fails at the plist copy step so a missing `--flavor` is noticed.

## Plugins: Swift packages first

`pubspec.yaml` turns Swift Package Manager on
(`flutter: config: enable-swift-package-manager: true`), so the Flutter tool
links each plugin that ships a Swift package through
`FlutterGeneratedPluginSwiftPackage`. Every plugin of the base does.

CocoaPods is the fallback for a plugin or SDK that ships only a pod (the ads
kit's mediation adapters). `ios/Podfile` maps every configuration to `:debug` /
`:release`; the Flutter tool runs `pod install` on each build. After changing
configurations run `pod install` from `ios/` (macOS).

## Firebase (default init)

Placeholder folders:

- `ios/config/dev/GoogleService-Info.plist`
- `ios/config/prod/GoogleService-Info.plist`

Drop the real files from Firebase Console (Project settings → Your apps → iOS).
The dev plist's `BUNDLE_ID` must match the dev bundle id; prod likewise.

Runner build phases (already registered in `project.pbxproj`):

| Phase | Runs on | Script |
|---|---|---|
| Copy Firebase GoogleService-Info.plist | every build | `scripts/copy-google-service.sh` (picks dev/prod from `$CONFIGURATION`; without its file a dev build goes on without Firebase, a prod build fails) |
| Firebase Crashlytics: upload dSYMs | `Release-*` / `Profile-*` | the Crashlytics `run` script: `${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run` (Swift package), else `${PODS_ROOT}/FirebaseCrashlytics/run` (pod); skipped if neither exists, or in a build without Firebase |

## Push notifications (FCM) — one-time manual steps (macOS / Apple portal)

1. Apple Developer → Identifiers → App ID: enable **Push Notifications**.
2. Create an APNs Auth Key (.p8) and upload it in Firebase Console → Project
   settings → Cloud Messaging (both dev and prod projects).
3. Xcode → Runner → Signing & Capabilities: add **Push Notifications** and
   **Background Modes → Remote notifications** (Info.plist already declares
   `UIBackgroundModes: remote-notification`).

`AppDelegate.swift` already calls `registerForRemoteNotifications()`; it fails
gracefully until the steps above are done.
