---
description: |
  MANUAL OPT-IN command. Start a new Flutter app from the team base template
  (the folder in $FLUTTER_BASE_DIR), or bring an existing Flutter app onto it.

  STRICT EXECUTION RULES:
  - NEVER run automatically as part of another command.
  - ALWAYS check `.claude/standards.optout` first — if present, ABORT.
  - ALWAYS read the base from disk at run time; never from memory.
  - ALWAYS show the plan and get explicit confirmation BEFORE any write.
  - Adopt mode MERGES (pubspec, gradle, manifests, Info.plist, di.dart) —
    never overwrite existing app code.
  - Keep the base's pinned Flutter version and package constraints — do not
    re-resolve to "latest".
  - Never run `flutter build` without asking.
  - After running (or being declined), save a memory entry.
---

# Setup Flutter Standards (from the base template)

```
BASE = $FLUTTER_BASE_DIR      (how it is found: .claude/base-location.md)
```

The base is the standard. See `.claude/skills/flutter-standards/SKILL.md` for
what it contains.

## Pre-flight

1. `.claude/standards.optout` in the target → abort:
   > "You opted out of flutter-standards for this project. Remove
   > `.claude/standards.optout` if you want to apply it now."
2. Memory shows a decline → mention it and confirm.
3. BASE exists? (`$BASE/pubspec.yaml` and `$BASE/tool/rename_app.dart`). If
   not → STOP: "I can't find the base template on this machine. Clone it,
   then set `FLUTTER_BASE_DIR` (see `.claude/base-location.md`)."
4. `flutter --version` must match the base's pin
   (`environment: flutter:` in `$BASE/pubspec.yaml`). If not → STOP and say
   which version to install.
5. Pick the mode — **New app** or **Adopt** — and confirm it with the user.

---

## Mode A — New app

### Collect

- Target folder (e.g. `app900_foo` next to the base) — must not exist or be
  empty
- `--package` (snake_case), `--name` (display name)
- `--android-id`, `--ios-id` (reverse-DNS)
- `--rc-prefix` (optional, e.g. `app900_`)
- Whether the app has a backend of its own. If not, delete the backend kit
  after the copy (README, "An app with no backend of its own")

### Plan to show

```
COPY   $BASE → <target>  (excluding .git, .dart_tool, build, generated files,
                          android/local.properties, ios/Pods, .idea,
                          .claude/settings.local.json, node_modules and the
                          dev server's data)
RUN    dart run tool/rename_app.dart --package … --name … --android-id … --ios-id … [--rc-prefix …]
RUN    git init
RUN    flutter pub get
RUN    dart run build_runner build --delete-conflicting-outputs
RUN    flutter gen-l10n
RUN    dart analyze
RUN    flutter test
```

### Apply (after an explicit yes)

```bash
BASE="$FLUTTER_BASE_DIR"
TARGET=<target>
mkdir -p "$TARGET"
tar -C "$BASE" -cf - \
  --exclude=.git --exclude=.dart_tool --exclude=build --exclude=.idea \
  --exclude='*.g.dart' --exclude='*.freezed.dart' --exclude='*.gr.dart' \
  --exclude='lib/gen/*.gen.dart' --exclude='lib/l10n/app_localizations*.dart' \
  --exclude=android/local.properties --exclude=android/.gradle \
  --exclude=ios/Pods --exclude=ios/Flutter/Generated.xcconfig \
  --exclude=ios/Flutter/ephemeral --exclude=ios/Flutter/flutter_export_environment.sh \
  --exclude=.claude/settings.local.json --exclude=.flutter-plugins-dependencies \
  --exclude=untranslated_messages.txt \
  --exclude=node_modules --exclude=tool/dev_server/data \
  . | tar -C "$TARGET" -xf -
cd "$TARGET"
dart run tool/rename_app.dart --package <pkg> --name "<Name>" \
  --android-id <android.id> --ios-id <ios.id> [--rc-prefix <prefix_>]
git init
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
dart analyze
flutter test
```

(The `.claude/templates/**/*.g.dart` sources are excluded by the `*.g.dart`
pattern — copy `.claude/templates/` separately if the target should keep the
ads kit.)

### Hand off (list these at the end of the turn)

- Update `CLAUDE.md` "What this repo is" for the new app.
- Firebase: `android/app/src/{dev,prod}/google-services.json`,
  `ios/config/{dev,prod}/GoogleService-Info.plist`. The dev app runs without
  them; a prod build fails.
- `TODO(human)` values: API base URLs, design size, privacy / store URLs,
  signing config.
- iOS (macOS): `pod install`, Push capability + APNs key.
- With a backend of its own: `api.openapi.yaml` with the app's endpoints, then
  sending it to the backend developer (README, "The app and its backend").
- Open the new folder in Claude Code — its `.claude/` and `CLAUDE.md` load
  automatically.

---

## Mode B — Adopt into an existing app

A refactor, not a copy. Propose and apply **one layer at a time**, each with
its own go-ahead. For every layer: read the base files, read the project's
equivalents, show the diff-level plan, merge.

1. **Detect conflicts.** Riverpod / Provider / GetX / go_router / injectable
   / fpdart in `pubspec.yaml` → STOP and ask whether to migrate.
2. **Tooling:** `analysis_options.yaml`, `l10n.yaml`, `.gitignore`,
   `.gitattributes`, pubspec `environment` pin + dependency constraints from
   the base (merge; keep the project's own extra deps).
3. **Claude config:** `.claude/` (rules, agents, commands, hooks,
   settings.json), `CLAUDE.md` (merge project-specific sections), `.mcp.json`.
4. **Core:** `lib/core/exceptions/`, `lib/core/shared/`, `lib/core/enum/`,
   `lib/core/constants/`.
5. **Boot:** `lib/app/app_config.dart`, `lib/main_{dev,prod}.dart`,
   `lib/app/observer/`, `lib/app.dart` (merge providers / observers).
6. **DI + routing:** merge `lib/app/di/di.dart` sections; merge
   `lib/app/navigation/` (keep the project's routes).
7. **Data:** `BaseRepository`, `DioFactory`, `DioInterceptor`,
   `LocalDataSource` (merge keys), drift `AppDatabase` (keep existing tables
   and schemaVersion — never reset migrations; the `contract_differences`
   table needs a migration step of its own).
8. **Backend kit,** when the app has a backend of its own: `api.openapi.yaml`,
   `tool/contract/`, `tool/dev_server/`, `lib/data/contract/`,
   `lib/domain/contract/` (README, "The app and its backend").
9. **Services:** remote config, FCM, local notifications, connectivity.
10. **Native flavors:** Android `build.gradle.kts` / `settings.gradle.kts` /
   `gradle.properties` / manifest / `ic_notification`; iOS xcconfigs,
   schemes, Podfile, build phases, `AppDelegate.swift`, `Info.plist`. Keep the
   project's real ids, names and signing.
11. **Verify:** codegen, `dart analyze`, `flutter test`. Offer (don't run) a
    build.

Existing repositories that throw keep working; migrating them to `Result` is
a separate, per-feature change — propose it, don't do it silently.

## Related

- Skill: `.claude/skills/flutter-standards/SKILL.md`
- Base docs: `$BASE/README.md`, `$BASE/CLAUDE.md`, `$BASE/ios/README-firebase.md`
