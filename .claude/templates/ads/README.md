# Optional add-on: AdMob (`/add-ads`)

Pre-cleaned AdMob templates for Android and iOS. NOT part of
the default scaffold — applied by the **`/add-ads`** command (asks
Android / iOS / Both first). ~106 files.

> Production ad ids, app ids, Adjust/Facebook tokens, Firebase ids and
> business route/screen maps have been **removed**. Test ids / `{{...}}`
> placeholders / one worked example per structure are kept. Never
> re-introduce real prod values into these templates.

## Layout

```
flutter/lib/core/admob/        32 Dart — shared layer (cleaned per rules)
  ads/ (+ads/loading/)         pools, widgets, coordinator, lifecycle, enums…
  model/ ad_config(.g).dart    json_serializable (regenerate after edits)
  service/                     ads_service (ATT iOS-only), shortcut (Android-
                               only), firebase/remote_config/internet
  utils/
flutter/assets/ads_unit_id/    dev/ (Google test ids) · prod/ (EXAMPLE_* — fill)
android/kotlin/                17 .kt ({{ANDROID_PACKAGE}} placeholder)
android/res/layout/            15 native-ad layouts
android/res/drawable/          9 (4 are neutral placeholders — rebrand)
android/res/values/colors_ads.xml + res/font/README_FONT.md (fonts not shipped)
android/snippets/              gradle×3 · proguard · AndroidManifest (MERGE)
ios/Ads/                       16 — CustomStyle/Enum/Factory/View(.xib)
ios/snippets/                  Podfile · AppDelegate · Info.plist (MERGE)
ios/assets/                    3 ad colorsets
flutter/test/unit/core/admob/  ADS_MODE tests (copied to test/unit/core/admob/)
```

## Ads level at build time (`ADS_MODE`)

`--dart-define=ADS_MODE=none|normal|full` fixes the ads level of a build
(useful for CI/test APKs). Leave it out (store builds,
`flutter run`) and the app decides as before, from remote config.

| `ADS_MODE` | Effect |
|---|---|
| *(not given)* | `AdsFlags.isFullAds` follows the app's own wiring |
| `full` / `normal` | `isFullAds` fixed to true / false; later assignments are ignored |
| `none` | `AdManager.isAdEnabled` is false for every placement and `AdsService.initMyAds` doesn't start the ads SDK |

Any other value throws at startup, so a typo never builds with remote-config
ads. Read the level only through `AdsFlags`; never add a second switch.

## Placeholders to fill (per project)

| Token | Where |
|---|---|
| `{{ANDROID_PACKAGE}}` | every `android/kotlin/*.kt` (package + `R` import) |
| `{{ADMOB_ANDROID_APP_ID}}` / `{{ADMOB_IOS_APP_ID}}` | AndroidManifest / Info.plist snippets (Google test ids shipped as default) |
| `EXAMPLE_*` | `flutter/assets/ads_unit_id/prod/*.json` |
| `{{ADJUST_APP_TOKEN}}` `{{AD_CONFIG_REMOTE_KEY}}` `{{CONSENT_TEST_DEVICE_HASHED_ID}}` | `service/ads_service.dart`, `service/remote_config.dart` |
| `AdMobKeys` / `AdRemoteKeys` / `AdFactory` / `setDefault*` | `ads/ad_enums.dart` (1 example each — fill in) |

## Known caveats (handled by `/add-ads`)

- **ButtonPosition.kt** is package-less in source; 6 factories `import
  ButtonPosition` bare — keep consistent if you add a package.
- Android **fonts** (Arial Rounded MT) are proprietary, not shipped —
  strip `@font` refs or supply TTFs (`res/font/README_FONT.md`).
- iOS **native-ad factory id strings** must match the Dart side; iOS
  `SmallNativeAdFactory` ships unregistered (commented).
- iOS native views need a `cta_background` image asset (graceful if
  absent). Add `Runner/Ads` to the Xcode project (`project.pbxproj`).
- The shared layer **depends on Firebase** — run `/setup-firebase` first.
- `proguard-ads.pro.snippet` is *recommended* GMS keep rules (release
  build minifies), not a verbatim port.

See `.claude/commands/add-ads.md` for the full integration flow, merge
rules, validation and output requirements.
