// lib/core/shared/utils/localization_helper.dart

import 'package:flutter/widgets.dart';

import '../../../app/di/di.dart';
import '../../../app/navigation/app_router.dart';
import '../../../l10n/app_localizations.dart';

/// Context-free access to localized strings, for places without a
/// [BuildContext] (e.g. repositories, notification builders). Resolves the
/// current context from the router's `navigatorKey`.
///
/// Prefer `context.l10n` inside widgets; use `L10n.tr` only when there is no
/// context available.
mixin L10n {
  static AppLocalizations get tr {
    final context = _currentContext();
    if (context != null) {
      return AppLocalizations.of(context);
    }
    // No navigator attached yet — called boot-time or from a background
    // isolate before the first route mounts. Degrade to English strings
    // instead of crashing on `currentContext!`.
    return lookupAppLocalizations(const Locale('en'));
  }

  /// The router's context, or null where there is none to read: no router
  /// registered (a background isolate, a unit test), or no Flutter binding,
  /// where reading a `GlobalKey` throws.
  static BuildContext? _currentContext() {
    if (!getIt.isRegistered<AppRouter>()) return null;
    try {
      return getIt<AppRouter>().navigatorKey.currentContext;
    } on FlutterError {
      return null;
    }
  }
}
