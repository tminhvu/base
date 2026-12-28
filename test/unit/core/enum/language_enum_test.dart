import 'dart:ui';

import 'package:base_app/core/enum/language_enum.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a script variant goes into the script slot of the locale', () {
    expect(
      Language.chineseTraditional.locale,
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
    expect(Language.chineseTraditional.locale.countryCode, isNull);
  });

  test('a region variant goes into the country slot of the locale', () {
    expect(
      Language.brazil.locale,
      const Locale.fromSubtags(languageCode: 'pt', countryCode: 'BR'),
    );
    expect(Language.brazil.locale.scriptCode, isNull);
  });

  test('no two languages give the same locale', () {
    final locales = Language.values.map((l) => l.locale).toList();

    expect(locales.toSet(), hasLength(locales.length));
  });

  test('every language the app ships text for is in the list', () {
    final listed = Language.values.map((l) => l.locale).toSet();

    for (final shipped in AppLocalizations.supportedLocales) {
      expect(listed, contains(shipped), reason: '$shipped');
    }
  });

  test('a language prints as its English name', () {
    expect('${Language.vietnamese}', 'Vietnamese');
  });
}
