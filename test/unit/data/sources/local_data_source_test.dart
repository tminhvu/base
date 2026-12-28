import 'package:base_app/data/sources/local_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<LocalDataSource> sourceWith(Map<String, Object> stored) async {
    SharedPreferences.setMockInitialValues(stored);
    return LocalDataSourceImpl(await SharedPreferences.getInstance());
  }

  test('a first install has no language and is not onboarded', () async {
    final source = await sourceWith({});

    expect(await source.getLanguageCode(), '');
    expect(await source.getLanguageSubtag(), '');
    expect(await source.getOnboarded(), isFalse);
  });

  test('each value is read back after it is written', () async {
    final source = await sourceWith({});

    await source.setLanguageCode('zh');
    await source.setLanguageSubtag('Hant');
    await source.setOnboarded(true);

    expect(await source.getLanguageCode(), 'zh');
    expect(await source.getLanguageSubtag(), 'Hant');
    expect(await source.getOnboarded(), isTrue);
  });

  test('the stored keys are the ones older installs wrote', () async {
    // A change of a key name would lose every user's saved language.
    final source = await sourceWith({
      'LANGUAGE_CODE': 'vi',
      'LANGUAGE_SUBTAG': 'VN',
      'ONBOARDED': true,
    });

    expect(await source.getLanguageCode(), 'vi');
    expect(await source.getLanguageSubtag(), 'VN');
    expect(await source.getOnboarded(), isTrue);
  });
}
