---
description: |
  MANUAL OPT-IN command. Add the base template's drift database layer to a
  project that doesn't have it yet. Projects created from the base
  (the folder in $FLUTTER_BASE_DIR) already include drift — nothing to do there.

  STRICT EXECUTION RULES:
  - NEVER run automatically or as part of another command.
  - If `lib/data/sources/database/app_database.dart` already exists, STOP and
    say drift is already wired.
  - ALWAYS show the plan and get explicit confirmation BEFORE any write.
  - MERGE into `di.dart` and `pubspec.yaml` — never overwrite.
---

# Setup Database (drift)

```
BASE = $FLUTTER_BASE_DIR      (how it is found: .claude/base-location.md)
```

Source of truth: the base's drift layer. Read these from BASE at run time:

- `lib/data/sources/database/app_database.dart` — `AppDatabase`,
  `forTesting` constructor, cumulative `if (from < N)` migrations
- `lib/app/di/di.dart` — the `registerLazySingleton<AppDatabase>` line
- `pubspec.yaml` — `drift`, `path`, `path_provider` (dependencies) and
  `drift_dev` (dev dependency), with the base's constraints. No
  `sqlite3_flutter_libs`: `sqlite3` 3.x brings its own SQLite build.

## Steps

1. Pre-check: Flutter project with `lib/app/di/di.dart` (get_it). If the DI
   file is elsewhere, ask where to register.
2. Plan: list the file copies + pubspec / di.dart merges. Get a yes.
3. Copy `app_database.dart` into `lib/data/sources/database/`.
4. Merge the pubspec entries; register `AppDatabase` in DI.
5. `flutter pub get` → `dart run build_runner build --delete-conflicting-outputs`
   → `dart analyze`.

Adding tables afterwards: see the header comment in `app_database.dart`
(define table → list it → bump `schemaVersion` → add an awaited
`if (from < N)` step → rerun build_runner).
