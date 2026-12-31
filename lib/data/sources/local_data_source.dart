// lib/data/sources/local_data_source.dart
//
// Generic key/value local persistence over `SharedPreferences` — for SMALL
// data only (flags, locale, a few ids). Structured / growing / queryable
// data goes in drift (`data/sources/database/`).
//
// NOTE: SharedPreferences is for NON-sensitive data only. Tokens / PII MUST
// go in `flutter_secure_storage` (registered in DI) instead.
import 'package:flutter/services.dart' show PlatformException;
import 'package:shared_preferences/shared_preferences.dart';

/// Every setter throws a [PlatformException] when the phone did not save the
/// value, so nothing looks saved that is not.
abstract class LocalDataSource {
  /// The user's selected language code (e.g. `en`, `es`). Empty string on
  /// first install (never chosen) — the localization layer then falls back
  /// to the device locale.
  Future<void> setLanguageCode(String code);
  Future<String> getLanguageCode();

  /// Script or country subtag of the selected language (`Hans`, `BR`).
  /// Empty string means "no subtag".
  Future<void> setLanguageSubtag(String subtag);
  Future<String> getLanguageSubtag();

  /// Whether the user has completed the first-launch flow.
  Future<void> setOnboarded(bool value);
  Future<bool> getOnboarded();
}

class LocalDataSourceImpl implements LocalDataSource {
  const LocalDataSourceImpl(this.prefs);

  /// Null when the phone's store could not be opened at launch: every value
  /// then reads as never chosen, and every setter throws, so the app starts
  /// as on a first launch and can say what it did not keep.
  final SharedPreferences? prefs;

  static const String _keyLanguageCode = 'LANGUAGE_CODE';
  static const String _keyLanguageSubtag = 'LANGUAGE_SUBTAG';
  static const String _keyOnboarded = 'ONBOARDED';

  /// The code of the [PlatformException] for a value the store did not save.
  static const String notSavedCode = 'not_saved';

  /// Waits for [write]; the store's "not written" answer becomes a throw, as
  /// the plugin's errors are.
  static Future<void> _saved(Future<bool>? write) async {
    if (write != null && await write) return;
    throw PlatformException(
      code: notSavedCode,
      message: 'The preferences store did not save the value',
    );
  }

  @override
  Future<void> setLanguageCode(String code) async {
    await _saved(prefs?.setString(_keyLanguageCode, code));
  }

  @override
  Future<String> getLanguageCode() async {
    return prefs?.getString(_keyLanguageCode) ?? '';
  }

  @override
  Future<void> setLanguageSubtag(String subtag) async {
    await _saved(prefs?.setString(_keyLanguageSubtag, subtag));
  }

  @override
  Future<String> getLanguageSubtag() async {
    return prefs?.getString(_keyLanguageSubtag) ?? '';
  }

  @override
  Future<void> setOnboarded(bool value) async {
    await _saved(prefs?.setBool(_keyOnboarded, value));
  }

  @override
  Future<bool> getOnboarded() async {
    return prefs?.getBool(_keyOnboarded) ?? false;
  }

  // JSON-list pattern — copy this shape to cache a SMALL list of models.
  // Encode on write, decode + map on read; tolerate corrupt/missing data.
  // Add `import 'dart:convert';` at the top of the file when you enable it.
  //
  // EXAMPLE (commented template — replace with your own):
  //
  // static const String _keyCachedItems = 'CACHED_ITEMS';
  //
  // Future<void> setCachedItems(List<ItemModel> items) async {
  //   final raw = jsonEncode(items.map((e) => e.toJson()).toList());
  //   await _saved(prefs?.setString(_keyCachedItems, raw));
  // }
  //
  // Future<List<ItemModel>> getCachedItems() async {
  //   final raw = prefs?.getString(_keyCachedItems);
  //   if (raw == null || raw.isEmpty) return <ItemModel>[];
  //   try {
  //     final decoded = jsonDecode(raw) as List<dynamic>;
  //     return decoded
  //         .map((e) => ItemModel.fromJson(e as Map<String, dynamic>))
  //         .toList();
  //   } on Object catch (_) {
  //     return <ItemModel>[];
  //   }
  // }
}
