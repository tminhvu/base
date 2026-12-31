import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/data/sources/local_data_source.dart';
import 'package:base_app/features/common/bloc/localization_bloc.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps the values in memory.
class _FakeLocalDataSource implements LocalDataSource {
  _FakeLocalDataSource({this.code = '', this.subtag = ''});

  String code;
  String subtag;
  bool onboarded = false;

  /// The phone saves nothing.
  bool isBroken = false;

  @override
  Future<String> getLanguageCode() async => code;

  @override
  Future<String> getLanguageSubtag() async => subtag;

  @override
  Future<bool> getOnboarded() async => onboarded;

  @override
  Future<void> setLanguageCode(String code) async {
    if (isBroken) {
      throw PlatformException(code: LocalDataSourceImpl.notSavedCode);
    }
    this.code = code;
  }

  @override
  Future<void> setLanguageSubtag(String subtag) async => this.subtag = subtag;

  @override
  Future<void> setOnboarded(bool value) async => onboarded = value;
}

void main() {
  /// The locale the bloc gives for a saved language code and subtag.
  Future<Locale> localeFor(String code, String subtag) async {
    final bloc = LocalizationBloc(
      _FakeLocalDataSource(code: code, subtag: subtag),
    );
    addTearDown(bloc.close);

    bloc.add(const LoadSavedLocalization());
    await pumpEventQueue();

    return bloc.state.locale;
  }

  test('a saved language is restored', () async {
    expect(await localeFor('vi', ''), const Locale('vi'));
  });

  test('a saved script goes back into the script slot', () async {
    expect(
      await localeFor('zh', 'Hant'),
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
  });

  test('a saved country goes back into the country slot', () async {
    expect(
      await localeFor('pt', 'BR'),
      const Locale.fromSubtags(languageCode: 'pt', countryCode: 'BR'),
    );
  });

  test('a saved pair the app no longer has keeps only the language', () async {
    expect(await localeFor('xx', 'YY'), const Locale('xx'));
  });

  test('a first install gets a language the app ships', () async {
    final locale = await localeFor('', '');

    expect(
      AppLocalizations.supportedLocales.map((l) => l.languageCode),
      contains(locale.languageCode),
    );
  });

  for (final (phone, shown) in [
    (const Locale('vi', 'VN'), 'vi'),
    (const Locale('es', 'MX'), 'es'),
    (const Locale('ja'), 'en'),
  ]) {
    test('first opened on a phone in $phone, it is in $shown', () async {
      final locale = await savedLocaleOf(
        _FakeLocalDataSource(),
        phoneLocale: () => phone,
      );

      expect(locale.languageCode, shown);
    });
  }

  test('the first frame is in the language the app was left in', () async {
    final source = _FakeLocalDataSource(code: 'vi');
    final bloc = LocalizationBloc(source, initial: await savedLocaleOf(source));
    addTearDown(bloc.close);

    expect(bloc.state.locale, const Locale('vi'));
  });

  for (final pick in const [
    LoadLocalization(Locale('es')),
    ChangeLocalization('es'),
  ]) {
    test('a language not kept goes back (${pick.runtimeType})', () async {
      final source = _FakeLocalDataSource(code: 'vi')..isBroken = true;
      final applied = <Locale>[];
      final bloc = LocalizationBloc(
        source,
        initial: const Locale('vi'),
        onLocaleApplied: (locale) async => applied.add(locale),
      );
      addTearDown(bloc.close);

      bloc.add(pick);
      await pumpEventQueue();

      expect(bloc.state.locale, const Locale('vi'));
      expect(bloc.state.saveFailure, isA<CacheFailure>());
      expect(applied, isEmpty);

      source.isBroken = false;
      bloc.add(pick);
      await pumpEventQueue();

      expect(bloc.state, const LocalizationState(locale: Locale('es')));
      expect(applied, [const Locale('es')]);
    });
  }

  test('LoadLocalization saves the language and tells the app', () async {
    final source = _FakeLocalDataSource();
    final applied = <Locale>[];
    final bloc = LocalizationBloc(
      source,
      onLocaleApplied: (locale) async => applied.add(locale),
    );
    addTearDown(bloc.close);
    const traditional = Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
    );

    bloc.add(const LoadLocalization(traditional));
    await pumpEventQueue();

    expect(bloc.state.locale, traditional);
    expect(source.code, 'zh');
    expect(source.subtag, 'Hant');
    expect(applied, [traditional]);
  });

  test('PreviewLocalization changes the screen but saves nothing', () async {
    final source = _FakeLocalDataSource(code: 'en');
    final applied = <Locale>[];
    final bloc = LocalizationBloc(
      source,
      onLocaleApplied: (locale) async => applied.add(locale),
    );
    addTearDown(bloc.close);

    bloc.add(const PreviewLocalization(Locale('es')));
    await pumpEventQueue();

    expect(bloc.state.locale, const Locale('es'));
    expect(source.code, 'en');
    expect(applied, isEmpty);
  });

  test('ChangeLocalization saves the code and clears the subtag', () async {
    final source = _FakeLocalDataSource(code: 'pt', subtag: 'BR');
    final bloc = LocalizationBloc(source);
    addTearDown(bloc.close);

    bloc.add(const ChangeLocalization('es'));
    await pumpEventQueue();

    expect(bloc.state.locale, const Locale('es'));
    expect(source.code, 'es');
    expect(source.subtag, '');
  });
}
