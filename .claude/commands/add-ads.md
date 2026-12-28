---
description: |
  MANUAL OPT-IN command. Integrate AdMob (native + Flutter shared layer)
  into a flutter-standards project from the pre-cleaned templates under
  .claude/templates/ads/. NOT part of
  /setup-flutter-standards (ads are a per-app monetization choice).

  STRICT EXECUTION RULES:
  - NEVER run automatically or as part of another command.
  - FIRST ask the user which platform(s): Android / iOS / Both.
  - Verify it's a flutter-standards project (lib/app/di/di.dart with getIt).
  - The shared layer couples Firebase — require/recommend `/setup-firebase`
    first; if missing, warn before proceeding.
  - ALWAYS show the full plan and get explicit confirmation BEFORE any write.
  - MERGE gradle / Podfile / AppDelegate / Info.plist / AndroidManifest /
    proguard / di.dart — NEVER overwrite whole files.
  - Resolve packages with `flutter pub add` (latest compatible with the
    project's Flutter/Dart SDK) — do not hardcode versions.
  - Sanitized templates only — never reintroduce production ad ids/secrets.
  - Save a memory entry recording what was integrated (platforms + date).
---

# Add Ads (AdMob)

Integrate the AdMob stack pre-cleaned per the project's ads cleanup rules.
Templates live at `.claude/templates/ads/` (`flutter/`,
`android/`, `ios/`). See `.claude/templates/ads/README.md` for the file map +
placeholder list.

## Step 0 — Ask the platform (MANDATORY, do this first)

> Which platform do you want to integrate AdMob ads for?
> - Android
> - iOS
> - Both

Do nothing else until the user answers. The Flutter shared layer (Step 2)
is applied for ALL choices; native steps run per the selection.

## Step 1 — Prerequisites & plan

1. Confirm it's a Flutter project (`pubspec.yaml` + `lib/`).
2. Confirm it's a flutter-standards project — `lib/app/di/di.dart` with
   `final getIt = GetIt.instance;`. If not, STOP: "Ads layer expects the
   flutter-standards scaffold (GetIt DI, app_router, firebase). Run
   `/setup-flutter-standards` first."
3. The ads layer uses Firebase (Analytics/Crashlytics/RemoteConfig).
   Firebase is wired if `lib/app/app_config.dart` calls
   `Firebase.initializeApp()` (base-template native default init) or
   `lib/firebase_options.dart` exists (flutterfire). If neither, WARN: "The
   ads layer needs Firebase. Run `/setup-firebase` first, or the
   analytics/remote-config calls will not compile." Offer to stop.
   NOTE: the kit's `service/remote_config.dart` / `firebase_service.dart`
   overlap the base's `RemoteConfigManager` — merge into the base's classes
   instead of adding a second Remote Config wrapper.
4. Detect the Android application package (from
   `android/app/build.gradle.kts` `namespace`/`applicationId`) — this
   replaces `{{ANDROID_PACKAGE}}`. Detect the iOS bundle id.
5. Show the full plan (every file copied/merged + `flutter pub add`
   command + placeholders the user must fill). Offer a dry-run. Proceed
   only on an explicit yes.

## Step 2 — Flutter shared layer (ALWAYS, both platforms)

1. Copy `.claude/templates/ads/flutter/lib/core/admob/` → project
   `lib/core/admob/` (preserve tree: `ads/`, `ads/loading/`, `model/`,
   `service/`, `utils/`). Copy `.claude/templates/ads/flutter/assets/ads_unit_id/`
   → project `assets/ads_unit_id/` and add it under `flutter: assets:` in
   `pubspec.yaml` (MERGE the assets list). Copy
   `.claude/templates/ads/flutter/test/unit/core/admob/` → project
   `test/unit/core/admob/` (the `ADS_MODE` tests).
   Keep `AdsFlags` as the only ads-level switch: test builds can pass
   `--dart-define=ADS_MODE=none|normal|full` (template README,
   "Ads level at build time"). If the app already wires `isFullAds` from
   remote config, keep that line; a fixed `ADS_MODE` overrides it.
2. Add packages (latest compatible — do NOT hardcode):
   ```bash
   flutter pub add google_mobile_ads flutter_adjust iabtcf_consent_info \
     app_tracking_transparency connectivity_plus rxdart quick_actions \
     shimmer flutter_screenutil json_annotation
   flutter pub add --dev build_runner json_serializable
   flutter pub get
   ```
   Notes: `flutter_screenutil` / `connectivity_plus` / `rxdart` /
   `json_annotation` may already be in a flutter-standards project — `pub
   add` is idempotent. If any import from `google_mobile_ads` or
   `flutter_adjust` does not resolve, report it (don't silently pin).
3. Generate: `dart run build_runner build --delete-conflicting-outputs`
   (regenerates `lib/core/admob/model/ad_config.g.dart`).
4. Wire into the app: register the ads services/coordinator in
   `lib/app/di/di.dart` (MERGE — add registrations, keep existing), and
   add the route observer to `MaterialApp.router` /
   `app/navigation/app_router.dart` per the ads layer's
   `ad_route_observer.dart` doc. Initialize `AdsService` in
   `app/app_config.dart` (MERGE into `init()`).

## Step 3 — Android native (if Android or Both)

Source: `.claude/templates/ads/android/`.

1. **Kotlin** → `android/app/src/main/kotlin/<package path>/`. Copy all
   17 `.kt`. Replace `{{ANDROID_PACKAGE}}` (package decl + `import
   {{ANDROID_PACKAGE}}.R`) with the detected package.
   - **MainActivity.kt**: MERGE — do not clobber an existing
     MainActivity. Port only the native-ad factory `register`/`unregister`
     calls + FlutterEngine setup; keep the project's existing
     MainActivity logic. The `// TODO(template):` markers show where
     business was removed.
   - **ButtonPosition.kt CAVEAT**: the source had NO package (top-level)
     and the 6 `*NativeAd.kt` factories use a bare `import ButtonPosition`.
     Either keep `ButtonPosition.kt` package-less AND keep those bare
     imports, OR add `package {{ANDROID_PACKAGE}}` to it AND rewrite the
     6 `import ButtonPosition` → `import {{ANDROID_PACKAGE}}.ButtonPosition`.
     Be consistent or Kotlin won't resolve it.
2. **Layouts** → `android/app/src/main/res/layout/` (15 files). Skip any
   name that already exists (warn on collision; don't overwrite).
3. **Resources** → `res/drawable/` (9; 4 are neutral placeholder shapes —
   tell the user to replace branded buttons), `res/values/colors_ads.xml`
   (MERGE the 5 colors into the project's `colors.xml`; rename on clash).
4. **Fonts CAVEAT**: layouts reference `@font/arialroundedmt*` (proprietary
   Arial Rounded MT, NOT shipped — see `res/font/README_FONT.md`). Either
   strip the `android:fontFamily="@font/arialroundedmt*"` lines from the
   copied layouts, or have the user supply the TTFs. Do NOT leave broken
   `@font` refs.
5. **Snippets** (MERGE only the missing lines, each has a `// MERGE into`
   header): `app_build_gradle.kts.snippet`, `build_gradle.kts.snippet`,
   `settings_gradle.kts.snippet`, `proguard-ads.pro.snippet` (RECOMMENDED
   GMS keep rules — release build minifies), `AndroidManifest-ads.snippet`
   (set the `com.google.android.gms.ads.APPLICATION_ID` meta-data to the
   real id; placeholder `{{ADMOB_ANDROID_APP_ID}}`, test default shipped).
   `play-services-ads` version: resolve the one matching the resolved
   `google_mobile_ads` plugin (do not hardcode the template's).

## Step 4 — iOS native (if iOS or Both)

Source: `.claude/templates/ads/ios/`.

1. Copy `ios/Ads/` → `ios/Runner/Ads/` (preserve
   CustomStyle/Enum/Factory/View structure; 16 files). Add the folder +
   files to the Xcode project (`project.pbxproj`) — flag this as a manual
   Xcode step if you cannot edit pbxproj safely.
2. **AppDelegate** — MERGE `snippets/AppDelegate-ads.snippet` into
   `ios/Runner/AppDelegate.swift`: `import GoogleMobileAds`,
   `GADMobileAds.sharedInstance().start(...)`, and the
   `FLTGoogleMobileAdsPlugin.registerNativeAdFactory(...)` block.
   **Factory id strings MUST match the Dart side** (e.g. `ExtraNative`,
   `BottomLargeNative`, `TopMediumNative`, `fullNative`,
   `BottomRecordingMediumNative`, …). `SmallNativeAdFactory` ships but is
   commented — register it only if the Dart side requests `smallNative`.
3. **Podfile** — MERGE `snippets/Podfile.snippet` (Google-Mobile-Ads-SDK
   + ATT/Adjust if used; mediation pods are commented opt-ins). Preserve
   existing pods + platform version. `pod install` afterwards.
4. **Info.plist** — MERGE `snippets/Info-plist-ads.snippet`:
   `GADApplicationIdentifier` ({{ADMOB_IOS_APP_ID}} — test id shipped),
   `NSUserTrackingUsageDescription`, `SKAdNetworkItems`. Don't duplicate
   existing keys.
5. Copy `ios/assets/*.colorset` into `ios/Runner/Assets.xcassets/`.
   The native ad views reference a `cta_background` image — tell the user
   to add one (graceful fallback to clear if missing).
6. **ATT**: iOS runs `showTrackingDialog` + `requestTrackingAuthorization`
   (in `ads_service.dart`, iOS-guarded). Android never runs ATT (guarded).

## Step 5 — Placeholders the user must fill

Report these and where:
- `{{ANDROID_PACKAGE}}` — auto-substituted in Step 3 (verify)
- `{{ADMOB_ANDROID_APP_ID}}` / `{{ADMOB_IOS_APP_ID}}` — AndroidManifest /
  Info.plist (test ids shipped as safe defaults)
- `assets/ads_unit_id/{dev,prod}/*.json` — replace `EXAMPLE_*` with real
  unit/app ids per environment (prod files intentionally hold no test ids)
- `{{ADJUST_APP_TOKEN}}`, `{{AD_CONFIG_REMOTE_KEY}}`,
  `{{CONSENT_TEST_DEVICE_HASHED_ID}}` — `service/ads_service.dart` /
  `service/remote_config.dart`
- `ad_enums.dart` — fill the example `AdMobKeys`/`AdRemoteKeys`/`AdFactory`
  /`setDefault*` entries with the project's real keys

## Step 6 — Validate

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze
flutter build apk  --debug   # if Android/Both
flutter build ios  --no-codesign --debug   # if iOS/Both
```
Confirm: no missing imports, no duplicate resources / Gradle deps / plist
keys / AndroidManifest entries / Pods. Hand analyzer/build failures to
`/flutter-build`.

## Cleanup status (already applied in the templates)

`ad_enums.dart` (business stripped → 1 example each), `ad_coordinator.dart`
(no push/popPredictiveMap), `ad_lifecycle_observer.dart` (ads-only;
`didChangeAppLifecycleState` slimmed to ads behaviour, host business
delegated out), `ads_service.dart` (ATT iOS-only, guarded on Android),
`shortcut_service.dart` (Android-only, iOS guarded), `assets/ads_unit_id`
(prod ids removed, 1 example, sanitized). Do not re-add business.

## Safety / merge rules

- Never blindly overwrite — MERGE; show a diff per file before writing.
- Preserve existing permissions, activities/services, pods, plist keys,
  Gradle plugins/repos/deps; don't duplicate.
- Don't copy unused assets/resources; don't leave broken `@font`/`@drawable`
  /image refs.
- Never touch `.git/`, `build/`, `.dart_tool/`, `Pods/`.

## Output (produce after integration)

- **Changed Files** — every merged file
- **New Files** — every copied file
- **Dependencies Added** — pub packages + pods + Gradle deps
- **Manual Steps Required** — Xcode pbxproj add of `Runner/Ads`, fill real
  ad ids, supply branded button drawables / `cta_background` / fonts,
  Firebase (`/setup-firebase`) if not done
- **Warnings** — merge conflicts, incompatible configs, unresolved imports,
  runtime risks (e.g. ButtonPosition package, font refs, factory-id sync)

## Related

- Prerequisite: `/setup-flutter-standards` (+ recommended `/setup-firebase`)
- Sibling opt-ins: `/setup-database-drift`, `/setup-firebase`
- Template map + placeholders: `.claude/templates/ads/README.md`
- After: `/flutter-build` → `/flutter-review`
