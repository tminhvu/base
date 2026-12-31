// The phone's preferences store can't be opened. In a file of its own: the
// other tests put a store in memory, which stays for the whole file.
import 'package:base_app/app/di/di.dart';
import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/data/sources/local_data_source.dart';
import 'package:base_app/features/common/bloc/localization_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // No plugin answers here, so opening the store throws.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the app still starts, as on a first launch', () async {
    addTearDown(getIt.reset);

    await configDependencies(env: Env.dev, baseUrl: 'https://api.test');
    await getIt.allReady();

    expect(await getIt<LocalDataSource>().getOnboarded(), isFalse);
    await expectLater(savedLocaleOf(getIt<LocalDataSource>()), completes);
  });
}
