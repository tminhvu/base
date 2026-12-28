---
description: |
  MANUAL OPT-IN command. Wire Firebase the base-template way (native default
  init per flavor — no flutterfire / firebase_options.dart) into a project that
  doesn't have it yet. Projects created from the base
  (the folder in $FLUTTER_BASE_DIR) already include Firebase — only the
  per-flavor config files are missing there.

  STRICT EXECUTION RULES:
  - NEVER run automatically or as part of another command.
  - If `AppConfig` already has `firebaseReady` + `Firebase.initializeApp()`,
    STOP: Firebase is wired; just list the missing config files.
  - ALWAYS show the plan and get explicit confirmation BEFORE any write.
  - MERGE gradle / Podfile / pbxproj / AppDelegate / Info.plist / di.dart —
    never overwrite whole files.
---

# Setup Firebase (base-template style)

```
BASE = $FLUTTER_BASE_DIR      (how it is found: .claude/base-location.md)
```

Firebase initializes with `Firebase.initializeApp()` and **no options**. Each
flavor picks its project from native files:

- Android: `android/app/src/<flavor>/google-services.json`
- iOS: `ios/config/<flavor>/GoogleService-Info.plist`, copied into the bundle
  by `ios/scripts/copy-google-service.sh`

## For a project created from the base

Nothing to wire. Tell the user to drop the four config files in and follow
`ios/README-firebase.md` (APNs key, Push capability, `pod install`).

## For another project — read these from BASE and port them

| Layer | Files in BASE |
|---|---|
| Boot + error handlers + gating | `lib/app/app_config.dart`, `lib/main_{dev,prod}.dart`, `lib/core/shared/utils/crash_reporter.dart`, `firebase_log.dart`, `lib/app/observer/bloc_observer.dart` |
| Failure reporting | `lib/core/exceptions/failure_logger.dart` |
| Services | `lib/core/remote_config/`, `lib/data/services/fcm_service.dart`, `lib/core/shared/utils/anonymous_auth.dart` |
| DI | Firebase section + `initializeServices()` in `lib/app/di/di.dart` |
| Android | `android/settings.gradle.kts` (google-services + crashlytics plugins), `android/app/build.gradle.kts`, manifest FCM meta-data |
| iOS | `ios/Podfile` (iOS 15), `ios/scripts/copy-google-service.sh`, the two Firebase build phases in `project.pbxproj`, `AppDelegate.swift`, `Info.plist` background mode |

Steps:
1. Ask which products (default: core, crashlytics, analytics, remote config,
   messaging; optional: firestore, auth).
2. Plan every file copy / merge; get a yes.
3. Port layer by layer; keep the project's ids and flavors.
4. `flutter pub get` → codegen → `dart analyze`.
5. Hand off: config files per flavor, APNs key, `pod install`, Console setup.
