// EXAMPLE — the sample feature from its cubits to the dev server and back,
// through the app's own graph. Delete with the feature.
import 'package:base_app/app/di/di.dart';
import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/data/contract/contract_watch.dart';
import 'package:base_app/features/sample/presentation/cubit/add_sample_item_cubit.dart';
import 'package:base_app/features/sample/presentation/cubit/sample_cubit.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/contract/watched_contract.dart';
import '../../support/dev_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DevServer server;
  late WatchedContract contract;

  setUpAll(() async => server = await DevServer.start());
  tearDownAll(() => server.stop());

  /// The app on a phone where nothing is kept yet, so of a user of its own.
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Base App',
      packageName: 'com.example.base_app',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await configDependencies(
      env: Env.dev,
      baseUrl: 'https://api.test',
      devServer: server.url,
    );
    contract = WatchedContract.ofApp();
    await getIt.unregister<ContractWatch>();
    getIt.registerSingleton<ContractWatch>(contract.checker);
  });
  tearDown(getIt.reset);

  T made<T extends Object>() => getIt<T>();

  test('what is added is in the list, page by page', () async {
    final list = made<SampleCubit>();
    final adding = made<AddSampleItemCubit>();
    addTearDown(list.close);
    addTearDown(adding.close);
    await list.load();
    expect(list.state.error, isNull);
    expect(list.state.items, isEmpty);

    for (var i = 1; i <= 21; i++) {
      await adding.add('Item $i');
    }
    await list.load();
    expect(list.state.items, hasLength(20));
    expect(list.state.items.first, adding.state.added);
    await list.loadMore();

    expect(list.state.items, hasLength(21));
    expect(list.state.items.last.name, 'Item 1');
    expect(list.state.hasMore, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(contract.said, isEmpty);
  });

  test('one that failed is added by the next try, once', () async {
    final adding = made<AddSampleItemCubit>();
    addTearDown(adding.close);
    await server.fail('createSampleItem', code: 'unavailable');
    await adding.add('Milk');
    expect(adding.state.error, isNotNull);

    await server.fail('createSampleItem');
    await adding.add('Milk');

    final list = made<SampleCubit>();
    addTearDown(list.close);
    await list.load();
    expect(list.state.items.map((item) => item.name), ['Milk']);
  });

  test('a build that is too old says so', () async {
    await server.fail('listSampleItems', code: 'updateRequired');
    addTearDown(() => server.fail('listSampleItems'));
    final list = made<SampleCubit>();
    addTearDown(list.close);

    await list.load();

    expect(list.state.error, contains('update'));
  });
}
