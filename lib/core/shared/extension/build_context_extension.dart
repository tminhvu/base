// lib/core/shared/extension/build_context_extension.dart

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';

/// Convenience accessors on [BuildContext]: `context.l10n`, `context.width`…
extension BuildContextExtension on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// Logical height of the whole screen (`MediaQuery`), not of this widget.
  double get height => MediaQuery.sizeOf(this).height;

  /// Logical width of the whole screen (`MediaQuery`), not of this widget.
  double get width => MediaQuery.sizeOf(this).width;

  /// Shortest screen side of at least 600 logical px — Material's tablet
  /// breakpoint, so a phone in landscape still counts as a phone.
  bool get isTablet => MediaQuery.sizeOf(this).shortestSide >= 600;

  /// The app's color tokens for the current look (light or dark). Falls back
  /// to the light ones under a theme that does not carry them.
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;

  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  TextTheme get textTheme => Theme.of(this).textTheme;

  /// Bottom system inset (navigation / gesture bar). Read from
  /// `MediaQuery.paddingOf`, so it is 0 below a `SafeArea` or `Scaffold`
  /// that already consumed it.
  double get bottomBarHeight => MediaQuery.paddingOf(this).bottom;

  /// Top system inset (status bar, notch); 0 once consumed, like
  /// [bottomBarHeight].
  double get statusBarHeight => MediaQuery.paddingOf(this).top;
}
