---
paths:
  - "android/**"
---
# Android build conventions

- **HCPP stays off** (`io.flutter.embedding.android.EnableHcpp` = `false` in
  the main manifest): it brings Impeller's SurfaceControl swapchain, which
  crashes inside the engine from Android 10 up, and Flutter 3.50's tool turns
  it on for any SDK not on the stable channel (a bare release tag counts as
  master).
- **AGP 9's new defaults are opted out of** in `android/gradle.properties`
  (built-in Kotlin, the new DSL, R8's keep-rule and resource-shrinking modes);
  the flavors' `resValue` needs `buildFeatures { resValues = true }`.
- **Release-only failures** (R8, resource shrinking) show only in a release
  build on a phone: `dart analyze` and the unit tests cannot see them. Add a
  keep rule to `proguard-rules.pro` for each SDK that uses reflection.
- **Crashlytics:** the Gradle plugin uploads the R8 mapping file in each
  release build. Native symbol upload is off.
- **Target API 36** (Flutter 3.50's default). On Android 16 the system draws
  the app edge to edge with no opt-out, and ignores an orientation lock on
  screens of 600dp or more: `setPreferredOrientations([portraitUp])` holds on
  phones only. A screen handles the insets (`SafeArea`) and a rotated layout.
- **Predictive back is on** (`android:enableOnBackInvokedCallback`). A screen
  that must intercept back uses `PopScope`, never `WillPopScope`.
- **Backup leaves shared preferences out** (`res/xml/data_extraction_rules.xml`,
  `backup_rules.xml`): flutter_secure_storage keeps its data there, and a
  restored copy cannot be decrypted. Do not add them back.
- **16 KB pages:** Google Play refuses an update whose 64-bit native libraries
  are not built for them. `dart run tool/check_page_size.dart <apk>` checks a
  built APK; a failing library comes from an old SDK.
