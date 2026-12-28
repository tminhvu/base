// End to end without a screen: the app's real dependency graph, built by the
// same `configDependencies` the app runs at boot, on the fake backend. A
// registration in the wrong order, or a feature whose fakes do not match its
// model, fails here.
import 'dart:ui';

import 'package:base_app/app/di/di.dart';
import 'package:base_app/app/navigation/app_router.dart';
import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/data/sources/fake/fake_backend.dart';
import 'package:base_app/data/sources/local_data_source.dart';
import 'package:base_app/features/sample/domain/sample_repository.dart';
import 'package:base_app/features/sample/presentation/cubit/sample_cubit.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  Future<void> boot({Env env = Env.dev, bool useFakeBackend = true}) async {
    SharedPreferences.setMockInitialValues({});
    await configDependencies(
      env: env,
      baseUrl: 'https://api.test',
      useFakeBackend: useFakeBackend,
    );
    await getIt.allReady();
    if (getIt.isRegistered<FakeBackend>()) {
      getIt<FakeBackend>().config.value = const FakeBackendConfig(
        delay: Duration.zero,
      );
    }
  }

  tearDown(getIt.reset);

  test('the graph resolves what a feature needs', () async {
    await boot();

    expect(getIt<Env>(), Env.dev);
    expect(getIt<Dio>().options.baseUrl, 'https://api.test');
    expect(getIt<BaseApi>(), isNotNull);
    expect(getIt<LocalDataSource>(), isNotNull);
    expect(getIt<AppRouter>(), isNotNull);
    expect(getIt<SampleRepository>(), isNotNull);
  });

  test('a page-scoped cubit is new each time, its repository is not', () async {
    await boot();

    expect(getIt<SampleCubit>(), isNot(same(getIt<SampleCubit>())));
    expect(getIt<SampleRepository>(), same(getIt<SampleRepository>()));
  });

  test('a feature loads its data through the whole stack', () async {
    await boot();
    final cubit = getIt<SampleCubit>();
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.error, isNull);
    expect(cubit.state.items, isNotEmpty);
  });

  test('a failure set on the fake backend reaches the state as text', () async {
    await boot();
    getIt<FakeBackend>().config.value = const FakeBackendConfig(
      delay: Duration.zero,
      failure: FakeFailure.offline,
    );
    final cubit = getIt<SampleCubit>();
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.error, en.error_check_connection);
    expect(cubit.state.isLoading, isFalse);
  });

  test('what the app saves is read back through the graph', () async {
    await boot();

    await getIt<LocalDataSource>().setLanguageCode('vi');

    expect(await getIt<LocalDataSource>().getLanguageCode(), 'vi');
  });

  test('the fake backend is never on in the prod flavor', () async {
    await boot(env: Env.prod);

    expect(getIt.isRegistered<FakeBackend>(), isFalse);
  });

  test('without the define, dev uses the real network client', () async {
    await boot(useFakeBackend: false);

    expect(getIt.isRegistered<FakeBackend>(), isFalse);
  });
}
