---
paths:
  - "**/*.dart"
  - "**/pubspec.yaml"
---
# Dart/Flutter Patterns (this stack)

> Extends [common/patterns.md](../common/patterns.md). The stack is FIXED:
> **Cubit (flutter_bloc) + get_it + auto_route + freezed / json_serializable +
> dio/retrofit + drift + shared_preferences + Firebase**. Do not introduce
> Riverpod, Provider, GetX, go_router, injectable or fpdart.

## Layout

```
lib/
├── main_dev.dart / main_prod.dart   flavor entrypoints → AppConfig.init(env) → runApp
├── app.dart                         root widget (MultiBlocProvider + ScreenUtilInit + MaterialApp.router)
├── app/                             composition root
│   ├── app_config.dart              boot order (error handlers → Firebase → DI → services)
│   ├── di/di.dart                   get_it registrations + initializeServices()
│   ├── navigation/                  AppRouter (auto_route) + transitions
│   └── observer/                    AppBlocObserver
├── core/                            cross-cutting, no feature logic
│   ├── exceptions/                  Failure (+ FailureKind), Result, failure_text, failure_logger, DioInterceptor
│   ├── remote_config/               RemoteConfigManager + RemoteKeys
│   ├── connectivity/                ConnectivityService (headless)
│   └── shared/{extension,utils}/    logger, crash_reporter, l10n helper…
├── domain/                          contracts and models several features share, pure Dart
├── data/                            app-wide data layer
│   ├── contract/                    what the backend sends, held to api.openapi.yaml
│   ├── repositories/                BaseRepository (Dio → Result)
│   ├── services/                    LocalNotificationService, FcmService
│   └── sources/                     BaseApi (retrofit), DioFactory, AuthInterceptor, LocalDataSource, database/
└── features/
    ├── cubit/                       BaseCubit / BaseState
    ├── common/bloc/                 LocalizationBloc
    ├── contract_differences/        for developers: where the backend differs from the YAML
    ├── sample/                      compiled example feature — copy its shape
    └── <feature>/
        ├── data/                    <feature>_repository_impl.dart, sources, DTOs
        ├── domain/                  <feature>_repository.dart (contract), entities — pure Dart
        └── presentation/            <feature>_page.dart, widgets/, cubit/
```

A new feature: `dart run tool/new_feature.dart <name>` writes these files in
the sample's shape, with its test, endpoint, DI lines and operation in
`api.openapi.yaml`.

Boundaries (`test/unit/architecture/layering_test.dart` fails on a break):
- `core/`, `domain/` and `data/` never import `features/`.
- `features/<a>/` never imports `features/<b>/` — share through the top-level
  `domain/` or a shared cubit (`features/cubit`, `common` and `widgets` are shared).
- `domain/` is pure Dart: no `package:flutter`, no Dio, no Firebase, nothing of
  `data/`.
- Imports inside `lib/` are **relative** (`prefer_relative_imports`).

## Errors: Result, never throw across layers

Repositories return `Result<T>` (`Ok` / `Err(Failure)`), built with
`BaseRepository.request(...)`:

```dart
class ProfileRepositoryImpl extends BaseRepository implements ProfileRepository {
  const ProfileRepositoryImpl({required this.api});
  final BaseApi api;

  @override
  Future<Result<Profile>> fetchProfile() =>
      request(() async => (await api.fetchProfile()).toEntity());
}
```

- Map data-source errors to a typed `Failure` at the repository boundary
  (`ServerFailure`, `UnauthorizedFailure`, `NetworkFailure`, `ParseFailure`,
  `CacheFailure`, `CancelledFailure`, `ValidationFailure`, `UnknownFailure`).
- Consume with an exhaustive `switch` — no `default:` (`no_default_cases`).
- In the `Err` case a cubit calls **`showFailure(failure)`** and nothing else.
  It reports the failure (`logFailure`: non-fatal to Crashlytics, skips
  cancelled and network failures), stops loading and shows the localized text
  of the failure's `FailureKind` (`failureText`). A cancelled request shows
  nothing.
- `FailureKind` is what the user can do (check the connection, try later,
  sign in again, change the input, update the app, retry, nothing). It is
  closed: a new data source maps into it in its `Failure` subtype; a text one
  screen needs is a new subtype in that feature's `domain/`, not a new kind.
- `Failure.message` is detail for logs — never shown. The exception is
  `ValidationFailure`, whose message the app writes for the user.

## State: Cubit + BaseState

- Feature cubits extend `BaseCubit<S>`; states extend `BaseState` and implement
  `copyWith` with the **sentinel** pattern (`Object? error = BaseState.errorSentinel`
  + `resolveError(error)`) — omitted fields are preserved, explicit `null`
  clears. Starting a new attempt: `copyWith(isLoading: true, error: null)`.
- Use `Bloc` (events) only for genuinely event-driven flows (e.g. localization).
- `CubitStatus` (`navigator` / `snackbar`) for one-shot UI signals, then
  `hideCubitStatus()`.
- High-frequency cubits: `with QuietBloc` to silence observer logging;
  override `logsChange` to keep the changes that matter (e.g. everything
  but a ticking clock). The observer prints a one-line summary (the
  state's `logLabel`, then the changed fields old → new);
  `BlocLogStyle.full` in `AppConfig.init` prints whole states instead.

Freezed is available for complex immutable models / unions:

```dart
@freezed
sealed class Profile with _$Profile {
  const factory Profile({required String id, required String name}) = _Profile;
  factory Profile.fromJson(Map<String, dynamic> json) => _$ProfileFromJson(json);
}
```

Simple DTOs: `@JsonSerializable()` + Equatable is fine. Rerun build_runner
after editing any annotated class.

## Dependency injection: get_it only

- Register in `lib/app/di/di.dart` (`configDependencies`), in dependency order.
- Repositories / services: `registerLazySingleton`.
- Page-scoped cubits: `registerFactory` → `BlocProvider(create: (_) => getIt<X>())`.
- App-wide / state-must-survive cubits: `registerLazySingleton` →
  **`BlocProvider.value(value: getIt<X>())`**. Never `BlocProvider(create:)`
  a singleton — the first dispose closes it ("Cannot emit new states after
  calling close").
- Constructor injection inside classes; `getIt<T>()` only at composition points
  (DI file, pages, app.dart).

## Navigation: auto_route

- Pages: `@RoutePage()` on `XxxPage`; generated route = `XxxRoute`
  (`replaceInRouteName: 'Page,Route'`).
- Register in `AppRouter.routes` via `routeWithFadeTransition` /
  `routeWithSlidingTransition` / `routeWithScaleFadeTransition`.
- Guards: implement `AutoRouteGuard`; add to `guards` (root) or per route.
- Regenerate after route changes:
  `dart run build_runner build --delete-conflicting-outputs`. A stale
  `app_router.gr.dart` produces confusing "undefined class XxxRoute" errors.
- Context-free navigation: `getIt<AppRouter>()`.

## Boot & services

- Anything awaited in `AppConfig.init` / `initializeServices()` runs **before
  `runApp()`** — a throw hangs the native splash with no visible error. Every
  non-essential service catches its own errors, and one that asks the phone goes
  through `startStep` (5 s at most).
- Nothing awaited there may wait on the network: start the call and expose a
  future instead, as `RemoteConfigManager.initConfig` does with `fetched`.
- Touch Firebase `.instance` only when `AppConfig.getInstance().firebaseReady`.
- Permission prompts are deferred to a screen with context — never at boot.

## The user's token

- `AuthInterceptor` (in `_ownBackendInterceptors`, `lib/app/di/di.dart`) sends the
  user's token and, on a 401, renews it once and repeats the request, a form
  too. The token is Firebase's (`FirebaseTokenSource`: a guest until they sign
  in), or a pretend one on the dev server (`DevServerTokenSource`). An app with a
  login of its own writes its own `AuthTokenSource` (tokens in
  `FlutterSecureStorage`).
- A token that can't be had right now is an `AuthTokenUnavailable`: the request
  fails as one without a connection.
- The refresh call goes through a Dio WITHOUT the interceptor — on the same
  Dio a refused refresh deadlocks the error queue.

## Storage

- `LocalDataSource` (SharedPreferences) → small, non-sensitive values only.
- `FlutterSecureStorage` → tokens, keys, PII.
- drift `AppDatabase` → structured / growing / queryable data. Migrations are
  cumulative `if (from < N)` steps, always awaited.

## Remote Config

- Keys in `RemoteKeys` (unprefixed), zero-value defaults in `remoteDefaults()`,
  typed getter on `RemoteConfigManager`. The platform prefix is appended at
  runtime — never hard-code it. Never put a real/secret value in defaults.
- Seed new keys in Firebase Console per flavor × per platform.
- Getters give the last activated values until this launch's fetch ends; a
  screen that needs the new ones awaits `RemoteConfigManager.instance.fetched`
  with its own timeout.

## References

- Agent: `flutter-reviewer` — widget / state / perf review checklist
- Agent: `dart-build-resolver` — analyzer / build / pub fixes
