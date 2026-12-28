// lib/core/theme/app_theme.dart
//
// The app's themes, built from [AppColors] so Material widgets (buttons,
// fields, dialogs) and the app's own widgets take their colors from the same
// tokens.

import 'package:flutter/material.dart';

import 'app_colors.dart';

final ThemeData appLightTheme = _buildTheme(AppColors.light, Brightness.light);

final ThemeData appDarkTheme = _buildTheme(AppColors.dark, Brightness.dark);

ThemeData _buildTheme(AppColors colors, Brightness brightness) {
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: colors.background,
    dividerColor: colors.divider,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.primary,
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      surface: colors.surface,
      onSurface: colors.text,
      error: colors.error,
    ),
    extensions: [colors],
  );
}
