// lib/core/enum/language_enum.dart

import 'dart:ui' show Locale;

/// Supported app languages (e.g. for a language picker). The list may be
/// larger than the shipping `AppLocalizations.supportedLocales` — a language
/// without an arb file falls back to English.
///
/// Variant languages carry the variant in the CORRECT BCP-47 field:
/// [countryCode] for region variants (Portuguese `pt_BR` / `pt_PT`),
/// [scriptCode] for script variants (Chinese `zh_Hans` / `zh_Hant`).
/// They must NOT be conflated: `Locale('zh', 'Hans')` puts the script
/// in the COUNTRY slot, and the generated l10n lookup (which switches
/// on `scriptCode` for zh) never matches — both Chinese variants then
/// silently resolve to the base `zh` bundle. Build locales via
/// [LanguageExtension.locale] only.
///
/// To add a language:
///   1. Append an entry here with [languageCode] (+ [countryCode] or
///      [scriptCode] for variants — match the arb filename: 2-letter
///      uppercase = country, 4-letter titlecase = script).
///   2. Add an `intl_<code>.arb` under `lib/l10n/`.
enum Language {
  english(languageName: 'English', languageCode: 'en'),
  vietnamese(
    languageName: 'Vietnamese',
    languageCode: 'vi',
    nativeLanguage: 'Tiếng Việt',
  ),
  spanish(
    languageName: 'Spanish',
    languageCode: 'es',
    nativeLanguage: 'Español',
  ),
  french(
    languageName: 'French',
    languageCode: 'fr',
    nativeLanguage: 'Français',
  ),
  hindi(languageName: 'Hindi', languageCode: 'hi', nativeLanguage: 'हिंदी'),
  brazil(
    languageName: 'Portuguese',
    languageCode: 'pt',
    nativeLanguage: 'Português (Brasil)',
    countryCode: 'BR',
  ),
  portugal(
    languageName: 'Portuguese',
    languageCode: 'pt',
    nativeLanguage: 'Português (Portugal)',
    countryCode: 'PT',
  ),
  arabic(languageName: 'Arabic', nativeLanguage: 'عربي', languageCode: 'ar'),
  bengali(languageName: 'Bengali', nativeLanguage: 'বাংলা', languageCode: 'bn'),
  russian(
    languageName: 'Russian',
    nativeLanguage: 'Pусский',
    languageCode: 'ru',
  ),
  german(languageName: 'German', nativeLanguage: 'Deutsch', languageCode: 'de'),
  japanese(languageName: 'Japanese', nativeLanguage: '日本語', languageCode: 'ja'),
  turkish(
    languageName: 'Turkish',
    nativeLanguage: 'Türkçe',
    languageCode: 'tr',
  ),
  korean(languageName: 'Korean', nativeLanguage: '한국어', languageCode: 'ko'),
  indonesian(
    languageName: 'Indonesian',
    nativeLanguage: 'Bahasa Indonesia',
    languageCode: 'id',
  ),
  chineseSimplified(
    languageName: 'Chinese',
    languageCode: 'zh',
    nativeLanguage: '简体中文',
    scriptCode: 'Hans',
  ),
  chineseTraditional(
    languageName: 'Chinese',
    languageCode: 'zh',
    scriptCode: 'Hant',
    nativeLanguage: '繁体中文',
  );

  const Language({
    required this.languageCode,
    required this.languageName,
    this.nativeLanguage,
    this.countryCode,
    this.scriptCode,
  });

  /// ISO 639-1 code (`en`, `pt`, `zh`).
  final String languageCode;

  /// Region variant (BCP-47 region subtag) — `pt_BR` / `pt_PT`.
  final String? countryCode;

  /// Script variant (BCP-47 script subtag) — `zh_Hans` / `zh_Hant`.
  final String? scriptCode;

  /// English name (`Chinese`).
  final String languageName;

  /// The name in the language itself (`繁体中文`).
  final String? nativeLanguage;

  @override
  String toString() => languageName;
}

extension LanguageExtension on Language {
  /// The correctly-slotted [Locale] for this entry — script and country
  /// each in their own BCP-47 field. Selection checks compare with
  /// `lang.locale == someLocale` (Locale's == covers all three fields).
  Locale get locale => Locale.fromSubtags(
    languageCode: languageCode,
    scriptCode: scriptCode,
    countryCode: countryCode,
  );
}
