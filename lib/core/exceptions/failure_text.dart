// lib/core/exceptions/failure_text.dart
//
// The ONE place a failure becomes text for the user, so every screen of every
// app says the same thing for the same kind, in the user's language. Lives
// apart from `failure.dart` because that file is pure Dart and this one needs
// the generated localizations.

import '../../l10n/app_localizations.dart';
import 'failure.dart';

/// The text to show for [failure], or null when there is nothing to show
/// (a cancelled request).
String? failureText(Failure failure, AppLocalizations l10n) {
  // Written by the app for the user, so shown as it is.
  if (failure is ValidationFailure) {
    return failure.message;
  }
  return switch (failure.kind) {
    FailureKind.checkConnection => l10n.error_check_connection,
    FailureKind.tryLater => l10n.error_try_later,
    FailureKind.signInAgain => l10n.error_sign_in_again,
    FailureKind.changeInput => l10n.error_change_input,
    FailureKind.updateApp => l10n.error_update_app,
    FailureKind.retry => l10n.error_generic,
    FailureKind.none => null,
  };
}
