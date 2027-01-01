# CLAUDE.md

Guidance for Claude Code in this repository. Detailed rules auto-load from
`.claude/rules/` — this file is the short, always-on version.

## What this repo is

**Base App** — a UI-free Flutter foundation template (Android + iOS). It ships
the infrastructure every app needs
(boot, flavors, DI, routing, error handling, networking, storage, Firebase,
notifications, remote config, connectivity) and **no screens** of an app: a
placeholder `HomePage` so it boots, and two plain pages for developers.
`features/sample/` is a compiled, tested example feature, from the API contract
to a plain page.

**The app and its backend.** `api.openapi.yaml` is the single source of truth
between the two, with the rules every request keeps and an example.
`tool/dev_server/` is a local server that answers it, so the app runs on a real
network before its backend exists, and `lib/data/contract/` holds what the real
backend sends to it. How to work with them: `.claude/rules/common/api-contract.md`.

New app from this template:
1. Copy / clone the repo, then
   `dart run tool/rename_app.dart --package my_app --name "My App" --android-id com.x.myapp --ios-id com.x.myapp [--rc-prefix app123_]`
2. `flutter pub get` → `dart run build_runner build --delete-conflicting-outputs`
   → `tool/dev_server/run_app.sh` (or `flutter run --flavor dev -t lib/main_dev.dart`).
3. Drop Firebase configs: `android/app/src/{dev,prod}/google-services.json`,
   `ios/config/{dev,prod}/GoogleService-Info.plist` (see
   `ios/README-firebase.md`). Without them a dev build runs without Firebase, and
   a prod build fails.
4. The app's endpoints go in `api.openapi.yaml`. An app with no backend of its own
   deletes the kit (README, "An app with no backend of its own").
5. `dart run tool/doctor.dart` lists what is still the template's (placeholder
   URLs, RC prefix, signing, `TODO(human)` values, the sample feature). The
   app is ready when it prints nothing.

New feature: `dart run tool/new_feature.dart <name>` writes it in the sample's
shape (model, entity, repository, cubit, test, endpoint, DI lines, and its
operation in `api.openapi.yaml`).

## Working preferences (load-bearing)

- **Propose, then code.** Propose the approach, ask questions, wait for an
  explicit go-ahead before editing — even for small tasks. Exploration is fine.
- **Never auto-commit.** After editing, report and stop. Commit only on an
  explicit "commit" / "push". "Looks good" is not a commit instruction.
- **Language:** chat replies in English.
- **Commits:** **English only.** Conventional Commits
  `type(scope): imperative summary` + body explaining why +
  `Co-Authored-By: Claude …` trailer (`.claude/rules/common/git-workflow.md`).
  PR titles and bodies in English too.
- **No unprompted builds.** Don't run `flutter build apk/appbundle/ipa` — they
  take minutes. Verify with `dart analyze` + a careful diff read; offer builds.
- **No unprompted agents.** Reviewer, planner and the other agents run only
  when the user asks (`.claude/rules/common/agents.md`).
- **Analyzer:** run `dart analyze` in the terminal. Don't use the Dart MCP
  `analyze_files` tool (hangs). Skip it if it doesn't finish in reasonable time.
- **Conservative cleanups.** No sweeping lint fixes, no whole-tree
  `dart format`, no deleting "unused" code that may be someone's WIP — only
  what the task needs. The format hook formats only the edited file.
- **User-facing controls need extra care** (close buttons, CTAs, back
  navigation): trace every code path. A guard flag read by both a handler and
  `PopScope` / `onWillPop` can self-cancel (`maybePop()` goes through the pop
  scope; `pop()` doesn't).
- **l10n is part of done.** New user-facing text goes into every
  `lib/l10n/intl_*.arb` in the same change.
- **Hand off manual steps.** End the turn by listing anything you can't do
  here (Xcode / macOS, App Store Connect, Play Console, Firebase Console,
  physical device) and leave `// TODO(human): …` breadcrumbs.
- **Dot-shorthand is valid** (Dart 3.10+): `const .all(10)`, `.zero` — don't
  flag it unless the analyzer does.
- **TODO ownership:** tag TODO / FIXME comments with an owner (e.g.
  `TODO(<name>): …`) so they are distinguishable from teammates' notes. (The
  template's `TODO(human)` markers are per-app values to fill in.)
- **Shared widget naming:** shared widgets get generic names matching their
  usage scope; when a second consumer appears, rename the class AND the file.
- **UI fine-tune passes:** while iterating on UI, defer tests broken by the
  churn and repair them once at the end, not per tweak.

## Stack (fixed)

| Concern | Choice |
|---|---|
| State | `flutter_bloc` — Cubit-first, `BaseCubit` / `BaseState` (sentinel `copyWith`) |
| DI | `get_it`, manual registrations in `lib/app/di/di.dart` |
| Routing | `auto_route` (`@RoutePage`, `AppRouter`) |
| Models | `freezed` + `json_serializable` |
| Errors | `Result<T>` (`Ok` / `Err(Failure)`) — repositories never throw; a `Failure` has a `FailureKind`, and `failureText` turns it into localized text |
| HTTP | `dio` + `retrofit`, `DioFactory`, `BaseRepository.request`; `AuthInterceptor` + `AuthTokenSource` (the Firebase user's token, renewed once on a 401) |
| Backend | `api.openapi.yaml`, a Node dev server that answers it, `ContractWatch` over what the real one sends |
| Storage | `shared_preferences` (small), `flutter_secure_storage` (secrets), `drift` (structured) |
| Firebase | core, crashlytics, analytics, remote config, messaging, firestore, auth, app check, performance — native default init per flavor |
| Theme | `AppColors` tokens (`ThemeExtension`, light + dark) in `lib/core/theme/`, read as `context.colors` |
| Notifications | `flutter_local_notifications` + FCM |
| Flavors | `dev` / `prod` (`main_dev.dart` / `main_prod.dart`) |
| Toolchain | Flutter **3.50.x** (pinned in `pubspec.yaml`), Dart ^3.11.4; AGP 9.3.1, Kotlin 2.4.20, Gradle 9.5.0; iOS plugins as Swift packages, CocoaPods as fallback |
| Checks | No CI: `.githooks/pre-push` runs the format check, `dart analyze`, `flutter test` and the dev server's tests (on with `git config core.hooksPath .githooks`) |
| Lints | `flutter_lints` + ~140 strict rules, `strict-casts` + `strict-inference`, relative imports |

Do not introduce Riverpod, Provider, GetX, go_router, injectable, fpdart or
mockito. Full patterns: `.claude/rules/dart/patterns.md`.

## Layout

```
lib/
  main_dev.dart / main_prod.dart   → AppConfig.init(env) → runApp(App)
  app.dart                         root widget
  app/        app_config (boot order) · di · navigation · observer
  core/       exceptions (Failure, Result, failure_text, DioInterceptor) ·
              remote_config · connectivity · constants · enum · theme ·
              shared/{extension,utils}
  domain/     contracts and models several features share, pure Dart
              (contract/, time/, record_id)
  data/       repositories (BaseRepository) · services (LocalNotification, Fcm) ·
              sources (BaseApi, DioFactory, AuthInterceptor and its token
              sources, AppBuildInterceptor, ContractInterceptor,
              PerformanceInterceptor, LocalDataSource, database/, fake/) ·
              contract (the check of the backend) · models
  features/   cubit (BaseCubit/BaseState) · common/bloc (LocalizationBloc) ·
              contract_differences (for developers) · sample (example feature)
              · <feature>/{data,domain,presentation}
  l10n/       intl_*.arb
test/unit/        unit tests, mirroring lib/ (+ architecture/, tool/)
test/integration/ real parts together, no screen (HTTP, database, DI graph,
                  dev server)
test/support/     shared test helpers (FakeHttpAdapter, LocalServer, DevServer)
tool/         rename_app.dart · new_feature.dart · doctor.dart ·
              check_page_size.dart · contract/ (the YAML as the app checks the
              backend by it) · dev_server/ (a local server that answers the YAML)
```

`core/`, `domain/` and `data/` never import `features/`; features never import
each other (`features/cubit`, `common`, `widgets` are shared); `domain/` is pure
Dart and never imports `data/`.
`test/unit/architecture/layering_test.dart` fails when one of these breaks.

## Conventions that bite

- **Pre-`runApp()` code must not throw.** Everything awaited in
  `AppConfig.init` / `initializeServices()` catches its own errors — a throw
  hangs the native splash with no visible error (`adb logcat | grep "zone error"`).
- **The start waits for no one for good**: a step of it that asks the phone goes
  through `startStep` (`lib/app/start_step.dart`), 5 s at most. The locale is
  read before `runApp()` (`savedLocaleOf`), so the first frame is in it.
- **An error's own text reaches Crashlytics only through `errorText` /
  `reportableError`** (`lib/core/exceptions/error_text.dart`): a database error
  repeats what was being written and a decoding error what was being read, which
  can be the user's own words.
- **An activity built anew gets its old intent again**: `MainActivity` drops it,
  so a notification tapped before is not opened a second time. It also takes no
  background mode or route from the launching intent, which any app can send.
- **The hidden navigation bar still reports its height** on Android, so the app's
  root takes it off every page and sheet (`withoutHiddenNavigationBar`).
- **A setting the phone did not save is a throw** (`LocalDataSource`), and a store
  that can't be opened at launch reads as a first launch.
- **Nothing awaited before `runApp()` waits on the network.** The Remote
  Config fetch runs in the background: getters give the last activated values
  (the defaults on a first launch) until
  `RemoteConfigManager.instance.fetched` completes; a screen that needs this
  launch's values awaits it with its own timeout. A debug build prints the
  time of each boot step as `[boot] …`.
- **Remote Config fetches at most every 12 hours in prod** (every launch in
  dev). A change published in the Console still arrives at once: the manager
  listens for it and activates it while the app runs, so a value can change
  between two reads in one session.
- **A tap runs inside `runExclusive`** (`BaseCubit`): a second call while the
  first is out does nothing. Pass `limit:` for work with no timeout of its own.
- **Fake backend:** `--dart-define=FAKE_API=true` in the dev flavor answers
  every request from `features/<name>/data/<name>_fakes.dart`;
  `getIt<FakeBackend>().config` makes answers slow or failing.
- **Gate Firebase** on `AppConfig.getInstance().firebaseReady` before touching
  any `.instance`.
- **A failure reaches the user one way:** the cubit calls
  `showFailure(failure)`, which logs it and shows the localized text of its
  `FailureKind`. `Failure.message` is for logs, never for the screen. A text
  one screen needs is a new `Failure` subtype, not a new kind.
- **Singleton cubits** (`registerLazySingleton`) are provided with
  `BlocProvider.value` — `BlocProvider(create:)` closes them on dispose.
- **Retries clear stale errors:** `copyWith(isLoading: true, error: null)`.
- **Remote Config keys** live in `RemoteKeys` unprefixed; the platform prefix
  is added at runtime. Zero-value defaults only — never real or secret values.
  Seed new keys in Console per flavor × platform.
- **Permission prompts are deferred** to a screen with context (never at boot).
- **Secrets never in git**: no tokens in pubspec git URLs, no `.env`, keystores
  or `key.properties` committed. Tokens go in `flutter_secure_storage` /
  Remote Config, never SharedPreferences.
- Async work touching `BuildContext` checks `context.mounted` after `await`.
- **Build-time ads mode:** keep the `dev` flavor with `lib/main_dev.dart`,
  and, once ads are added, read the ads level only through `AdsFlags` from
  `--dart-define=ADS_MODE=none|normal|full` (ads template README).
- **Dart 3.14's release compiler crashes on one shape of code**
  (`linearscan.cc: unreachable code`): a `final` local set inside a `switch`
  over `Result`, one case returning, then captured by a closure. Only a
  release build runs that compiler.
- Generated files (`*.g.dart`, `*.freezed.dart`, `*.gr.dart`, `lib/gen/`,
  `lib/l10n/app_localizations*.dart`) are gitignored — regenerate, never edit.
- `tool/new_feature.dart` holds the sample feature as templates; a test fails
  when the two differ, so change both together.

Android build conventions (HCPP, AGP 9 defaults) load with files under
`android/`; UI conventions load with presentation files.

## Testing policy

- **Every test that needs no screen is written, with the change:** unit
  (`test/unit/`), integration with real parts (`test/integration/`: the API
  client on a local HTTP server, the database, the DI graph on the fake
  backend), and contract tests: a feature's fakes decode through its model,
  they follow `api.openapi.yaml`, and each endpoint is an operation there.
- **Undo a fix once and see a test fail**: a test that passes either way proves
  nothing. A stand-in is as slow and as long as the real thing.
- **No test renders a widget or needs a device** — no widget, golden,
  `integration_test` or on-device E2E test. UI is checked by driving an
  emulator or a device, when the user asks.
- A feature made by `tool/new_feature.dart` comes with the sample's tests.
- Keep every test green when touching the code it covers.

## Commands

| Action | Command |
|---|---|
| Install deps | `flutter pub get` |
| Codegen | `dart run build_runner build --delete-conflicting-outputs` |
| l10n | `flutter gen-l10n` |
| Analyze | `dart analyze` |
| Format a file | `dart format path/to/file.dart` |
| Format check | `dart format --output=none --set-exit-if-changed lib test tool` |
| Unit tests | `flutter test` (one run at a time: two in one folder break each other's SQLite) |
| Single test | `flutter test test/unit/path/foo_test.dart` (`--name "pattern"` to filter) |
| New feature | `dart run tool/new_feature.dart <name>` |
| Template leftovers | `dart run tool/doctor.dart` |
| 16 KB check of an APK | `dart run tool/check_page_size.dart <apk>` |
| Run dev | `flutter run --flavor dev -t lib/main_dev.dart` |
| Dev server and the app on it | `tool/dev_server/run_app.sh` |
| Dev server tests | `npm test` in `tool/dev_server` |
| After a change of the YAML | `dart run tool/contract/build.dart` |
| Run dev on the fake backend | `flutter run --flavor dev -t lib/main_dev.dart --dart-define=FAKE_API=true` |
| Run prod | `flutter run --flavor prod -t lib/main_prod.dart` |
| Launcher icons | `dart run flutter_launcher_icons` |
| Release APK | `flutter build apk --flavor prod -t lib/main_prod.dart` (only when asked) |

## Slash commands

- `/flutter-build` — fix analyzer / build errors (dart-build-resolver)
- `/flutter-test` — run and repair unit tests
- `/flutter-review` — review against this stack (flutter-reviewer)
- `/changelog` — update `CHANGELOG.md` for a release or backfill from git history
- `/setup-flutter-standards` — **opt-in only**, never proactive: create a new
  app from this base (copy + `tool/rename_app.dart`) or adopt an existing app
  onto it. `.claude/base-location.md` says how a command finds the base.
- `/setup-firebase`, `/setup-database-drift` — port this base's Firebase /
  drift wiring into a project that lacks it. Already wired here.
- `/add-ads` — AdMob kit in `.claude/templates/ads/`; ads are not part of the
  base code yet.

## Rules (auto-loaded)

- `.claude/rules/common/` — development-workflow, git-workflow, testing,
  coding-style, code-review, security, patterns, agents
- `.claude/rules/dart/` — patterns (stack), coding-style, testing, security,
  hooks, ui
- `.claude/rules/android/` — build
