---
paths:
  - "**/*.dart"
  - "**/pubspec.yaml"
  - "**/analysis_options.yaml"
---
# Dart/Flutter Testing

> Extends [common/testing.md](../common/testing.md).

## Policy (overrides any generic TDD / coverage guidance)

- **Every test that needs no screen is written, with the change**: unit,
  integration, end to end on the fake backend, contract.
- **No test renders a widget or needs a device. Ever.** No widget tests,
  golden tests, `integration_test`, or Patrol flows — don't write them, don't
  propose them, don't flag their absence in reviews. UI is checked by driving
  an emulator or a device, when the user asks.
- A feature made by `tool/new_feature.dart` comes with the sample's tests;
  keep them passing, and add to them, as the feature changes.
- No coverage number is a target. A test exists because a behaviour matters.

## Tools

- `flutter_test` runner, **mocktail** for mocks (no codegen; never mockito)
- `FakeHttpAdapter` (`test/support/`) — a real Dio / retrofit API / repository
  with no network, one answer per test
- `FakeBackend` (`lib/data/sources/fake/`) — the app's own fake server, with a
  feature's registered answers and its failure modes
- `DevServer` (`test/support/`) — `tool/dev_server/` run for a test, over the
  YAML; `fail` makes an operation fail
- `WatchedContract` (`test/support/contract/`) — what the app's own check of the
  backend found
- `LocalServer` (`test/support/`) — a real HTTP server on this machine, for
  real sockets, headers, JSON decoding and timeouts
- `captureLogs` (`test/support/`) — what the app's logger got, to assert that
  a secret is not logged
- `AppDatabase.forTesting(NativeDatabase.memory())` for drift
- `SharedPreferences.setMockInitialValues`, `PackageInfo.setMockInitialValues`
- `fake_async` for timers

## Location

```
test/
├── unit/                    mirrors lib/
│   ├── architecture/        the import rules between layers
│   ├── app/                 bloc observer
│   ├── core/…               failures and their text, logging, remote config,
│   │                        connectivity, theme, enums, helpers
│   ├── data/…               base repository, interceptors, fake backend,
│   │                        local storage, models
│   ├── features/…           BaseState, BaseCubit, LocalizationBloc, and each
│   │                        feature's cubit on its real repository
│   └── tool/…               rename_app, new_feature, doctor, check_page_size
├── integration/             real parts together, still no screen
│   ├── api_over_http_test.dart           the client stack on a LocalServer
│   ├── app_follows_contract_test.dart    endpoints and fakes against the YAML
│   ├── dev_server/                       a feature over the dev server
│   ├── auth_refresh_over_http_test.dart  token refresh over real HTTP
│   ├── app_database_test.dart            drift on a real SQLite engine
│   └── app_wiring_test.dart              the DI graph on the fake backend
└── support/                 helpers shared by tests
```

## Shapes

- **A cubit** is tested on its REAL repository with a fake network
  (`test/unit/features/sample/sample_cubit_test.dart` is the reference). Mock
  the repository only for a state the network cannot produce.
- **A failure** is asserted by its kind or by the localized text of that
  kind (`lookupAppLocalizations(const Locale('en')).error_try_later`), never
  by the log message.
- **A new endpoint** gets its fake answer, and the feature's "fake answers
  decode" test then covers its model. `app_follows_contract_test.dart` holds
  both to `api.openapi.yaml`.
- **Tests of the tools that read the YAML** use the small one in
  `test/support/contract/fixture.openapi.yaml`, so the app's own can change.
- Construct cubits directly — don't go through `getIt`, except in
  `app_wiring_test.dart`, which tests the graph itself.
- A test that needs the real HTTP client starts a `LocalServer` (it turns
  flutter_test's HTTP block off). No test calls a real remote server.
- `logFailure` / `reportZoneError` are safe in tests (guarded on
  `Firebase.apps`).
- Name tests by behavior: `'emits error when the repository fails'`.

## Commands

```bash
flutter test                                   # all
flutter test test/unit                         # unit only
flutter test test/integration                  # integration only
flutter test test/unit/data/repositories/base_repository_test.dart
flutter test --name "maps 401"                 # filter
```

One run at a time in a folder: two together break each other's SQLite.

The first run after `flutter clean` builds SQLite for the database test and
takes about two minutes; later runs take seconds.
