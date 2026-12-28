// lib/features/common/bloc/localization_bloc.dart
import 'dart:ui' show PlatformDispatcher;

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/enum/language_enum.dart';
import '../../../data/sources/local_data_source.dart';
import '../../../l10n/app_localizations.dart';

/// Drives the app `Locale` and persists the chosen language + subtag.
///
/// Wire it at the top of the widget tree (see `app.dart`):
/// ```dart
/// BlocProvider(
///   create: (_) => LocalizationBloc(getIt<LocalDataSource>())
///     ..add(const LoadSavedLocalization()),
/// );
/// ```
/// Feed `state.locale` into `MaterialApp.router(locale: ...)` via a
/// `BlocBuilder<LocalizationBloc, LocalizationState>`.
///
/// Three write events:
///   - [LoadLocalization]  — pass a fully-built [Locale] (with optional
///     country subtag). Emits AND persists to disk. Use when a change
///     should stick across restarts.
///   - [PreviewLocalization] — emits a new locale in-memory without
///     touching disk. Used by the in-app language settings page for
///     the "preview until confirmed" UX (tap = preview, check =
///     commit via [LoadLocalization], back = revert via another
///     preview to the original locale).
///   - [ChangeLocalization] — legacy string-code variant retained so
///     existing callers keep compiling. Prefer [LoadLocalization].

sealed class LocalizationEvent extends Equatable {
  const LocalizationEvent();

  @override
  List<Object?> get props => [];
}

/// Read the persisted language code + subtag and apply them.
final class LoadSavedLocalization extends LocalizationEvent {
  const LoadSavedLocalization();
}

/// Persist [locale] (language + optional country subtag) and emit.
final class LoadLocalization extends LocalizationEvent {
  const LoadLocalization(this.locale);

  final Locale locale;

  @override
  List<Object?> get props => [locale];
}

/// Emit [locale] in-memory only — no persistence to LocalDataSource.
/// The next cold start will read whatever locale was last committed
/// via [LoadLocalization] (or the persisted default).
final class PreviewLocalization extends LocalizationEvent {
  const PreviewLocalization(this.locale);

  final Locale locale;

  @override
  List<Object?> get props => [locale];
}

/// Legacy single-string variant. Prefer [LoadLocalization].
final class ChangeLocalization extends LocalizationEvent {
  const ChangeLocalization(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => [languageCode];
}

class LocalizationState extends Equatable {
  const LocalizationState({this.locale = const Locale('en')});

  /// The app's locale. English until [LoadSavedLocalization] has run.
  final Locale locale;

  LocalizationState copyWith({Locale? locale}) {
    return LocalizationState(locale: locale ?? this.locale);
  }

  @override
  List<Object?> get props => [locale];
}

class LocalizationBloc extends Bloc<LocalizationEvent, LocalizationState> {
  LocalizationBloc(this._localDataSource, {this.onLocaleApplied})
    : super(const LocalizationState()) {
    on<LoadSavedLocalization>(_onLoadSavedLocalization);
    on<LoadLocalization>(_onLoadLocalization);
    on<PreviewLocalization>(_onPreviewLocalization);
    on<ChangeLocalization>(_onChangeLocalization);
  }

  final LocalDataSource _localDataSource;

  /// Fires after the locale is COMMITTED (LoadSaved / Load / Change) —
  /// hook side effects that must follow the language (e.g. re-caching
  /// localized notification strings, rescheduling). NOT called for
  /// [PreviewLocalization]: previews are transient and often bounce back.
  final Future<void> Function(Locale locale)? onLocaleApplied;

  Future<void> _onLoadSavedLocalization(
    LoadSavedLocalization event,
    Emitter<LocalizationState> emit,
  ) async {
    final code = await _localDataSource.getLanguageCode();
    final subtag = await _localDataSource.getLanguageSubtag();
    final Locale locale;
    if (code.isEmpty) {
      // First install — no locale persisted. Inherit the phone's
      // primary system locale if we ship a translation for it,
      // otherwise fall back to English. Match on language code only
      // (region subtag is intentionally dropped; a `pt_BR` phone
      // resolves to `pt` unless we ship `pt_BR` specifically).
      locale = _pickFirstInstallLocale();
    } else {
      locale = _localeFromPersisted(code, subtag);
    }
    emit(state.copyWith(locale: locale));
    await onLocaleApplied?.call(locale);
  }

  /// Rebuild a [Locale] from the persisted (languageCode, subtag) pair
  /// by matching against the [Language] enum — the single source of
  /// truth for which BCP-47 slot a stored subtag belongs in ('Hans' is
  /// a SCRIPT, 'BR' is a COUNTRY; `Locale(code, subtag)` would shove
  /// both into the country slot and break the zh script lookup).
  /// Storage format is unchanged, so pre-fix installs reinterpret
  /// correctly with no migration.
  Locale _localeFromPersisted(String code, String subtag) {
    final variant = subtag.isEmpty ? null : subtag;
    for (final lang in Language.values) {
      if (lang.languageCode == code &&
          (lang.scriptCode ?? lang.countryCode) == variant) {
        return lang.locale;
      }
    }
    // Persisted combo no longer in the enum (e.g. a removed language) —
    // degrade to language-only rather than guessing slots.
    return Locale(code);
  }

  Locale _pickFirstInstallLocale() {
    final devicePrimary = PlatformDispatcher.instance.locale;
    // Prefer an exact language+script match (`zh_Hant` phone →
    // `zh_Hant`) so Traditional-Chinese devices don't collapse to the
    // base Simplified bundle, then language+country (`pt_BR` →
    // `pt_BR`), then language-code-only, then English.
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == devicePrimary.languageCode &&
          supported.scriptCode != null &&
          supported.scriptCode == devicePrimary.scriptCode) {
        return supported;
      }
    }
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == devicePrimary.languageCode &&
          supported.countryCode == devicePrimary.countryCode) {
        return supported;
      }
    }
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == devicePrimary.languageCode) {
        return supported;
      }
    }
    return const Locale('en');
  }

  Future<void> _onLoadLocalization(
    LoadLocalization event,
    Emitter<LocalizationState> emit,
  ) async {
    emit(state.copyWith(locale: event.locale));
    await _localDataSource.setLanguageCode(event.locale.languageCode);
    // Persist whichever slot carries the variant — script (zh_Hans /
    // zh_Hant) or country (pt_BR / pt_PT). Restored via
    // [_localeFromPersisted], which maps it back to the right slot.
    await _localDataSource.setLanguageSubtag(
      event.locale.scriptCode ?? event.locale.countryCode ?? '',
    );
    await onLocaleApplied?.call(event.locale);
  }

  void _onPreviewLocalization(
    PreviewLocalization event,
    Emitter<LocalizationState> emit,
  ) {
    // No callback — preview is transient and often bounces back.
    emit(state.copyWith(locale: event.locale));
  }

  Future<void> _onChangeLocalization(
    ChangeLocalization event,
    Emitter<LocalizationState> emit,
  ) async {
    await _localDataSource.setLanguageCode(event.languageCode);
    await _localDataSource.setLanguageSubtag('');
    final locale = Locale(event.languageCode);
    emit(state.copyWith(locale: locale));
    await onLocaleApplied?.call(locale);
  }
}
