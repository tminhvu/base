// lib/features/common/bloc/localization_bloc.dart
import 'dart:ui' show PlatformDispatcher;

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/enum/language_enum.dart';
import '../../../core/exceptions/failure.dart';
import '../../../core/exceptions/failure_logger.dart';
import '../../../data/sources/local_data_source.dart';
import '../../../l10n/app_localizations.dart';

/// Drives the app `Locale` and persists the chosen language + subtag.
///
/// Wire it at the top of the widget tree (see `app.dart`):
/// ```dart
/// BlocProvider(
///   create: (_) => LocalizationBloc(
///     getIt<LocalDataSource>(),
///     initial: locale,
///   ),
/// );
/// ```
/// with the locale of [savedLocaleOf], read before the first frame.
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

/// Read the persisted language code + subtag again and apply them: they
/// changed elsewhere than through this bloc.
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
  const LocalizationState({this.locale = const Locale('en'), this.saveFailure});

  /// The app's locale.
  final Locale locale;

  /// Why the language last picked could not be kept, in which case [locale]
  /// is back at the one before; null once a pick is kept.
  final Failure? saveFailure;

  /// The state with [locale], when given; a save failure is not carried
  /// over, as each change of the locale starts clean.
  LocalizationState copyWith({Locale? locale}) {
    return LocalizationState(locale: locale ?? this.locale);
  }

  @override
  List<Object?> get props => [locale, saveFailure];
}

/// The locale the app was last put in, or on its first launch the phone's
/// own when the app ships a translation for it, English otherwise.
Future<Locale> savedLocaleOf(
  LocalDataSource store, {
  Locale Function() phoneLocale = _localeOfPhone,
}) async {
  final code = await store.getLanguageCode();
  if (code.isEmpty) return _firstInstallLocale(phoneLocale());
  return _localeFromPersisted(code, await store.getLanguageSubtag());
}

Locale _localeOfPhone() => PlatformDispatcher.instance.locale;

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

Locale _firstInstallLocale(Locale devicePrimary) {
  // Prefer an exact language+script match (`zh_Hant` phone →
  // `zh_Hant`) so Traditional-Chinese devices don't collapse to the
  // base Simplified bundle, then language+country (`pt_BR` →
  // `pt_BR`), then language-code-only (a `pt_BR` phone gets `pt` unless
  // `pt_BR` is shipped), then English.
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

class LocalizationBloc extends Bloc<LocalizationEvent, LocalizationState> {
  /// [initial] is what the first frame is in: that of [savedLocaleOf].
  LocalizationBloc(
    this._localDataSource, {
    Locale initial = const Locale('en'),
    this.onLocaleApplied,
  }) : super(LocalizationState(locale: initial)) {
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
    final locale = await savedLocaleOf(_localDataSource);
    emit(state.copyWith(locale: locale));
    await onLocaleApplied?.call(locale);
  }

  Future<void> _onLoadLocalization(
    LoadLocalization event,
    Emitter<LocalizationState> emit,
  ) => _pick(event.locale, emit);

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
  ) => _pick(Locale(event.languageCode), emit);

  /// Shows [locale] at once and keeps it. One that can't be kept is taken
  /// back: the next launch would be in the language before.
  Future<void> _pick(Locale locale, Emitter<LocalizationState> emit) async {
    final previous = state.locale;
    emit(state.copyWith(locale: locale));
    try {
      await _localDataSource.setLanguageCode(locale.languageCode);
      // Persist whichever slot carries the variant — script (zh_Hans /
      // zh_Hant) or country (pt_BR / pt_PT). Restored via
      // [_localeFromPersisted], which maps it back to the right slot.
      await _localDataSource.setLanguageSubtag(
        locale.scriptCode ?? locale.countryCode ?? '',
      );
    } on PlatformException catch (error, stackTrace) {
      final failure = CacheFailure(
        'Could not save the app language: ${error.code}',
        stackTrace: stackTrace,
      );
      logFailure(failure);
      emit(LocalizationState(locale: previous, saveFailure: failure));
      return;
    }
    await onLocaleApplied?.call(locale);
  }
}
