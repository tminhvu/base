// lib/core/theme/app_colors.dart

import 'package:flutter/material.dart';

/// The app's color tokens: ONE token per meaning, never per hex value. Two
/// meanings that share a hex today still get two tokens, so one can change
/// without the other.
///
/// A widget reads them from the theme (`context.colors.textMuted`), never
/// from a constant, so the light and the dark look come from the same code.
///
/// Adding a token: a field, the constructor, [light], [dark], [copyWith],
/// [lerp]. The test of this file fails when [lerp] forgets one.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.primary,
    required this.onPrimary,
    required this.text,
    required this.textMuted,
    required this.divider,
    required this.error,
  });

  // TODO(human): the app's real colors, from its design file.
  static const light = AppColors(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF4F5F7),
    primary: Color(0xFF2962FF),
    onPrimary: Color(0xFFFFFFFF),
    text: Color(0xFF14161A),
    textMuted: Color(0xFF5C6370),
    divider: Color(0xFFE1E4E8),
    error: Color(0xFFB3261E),
  );

  // TODO(human): the dark look, or delete it (and `darkTheme` in
  // `lib/app.dart`) when the app has one look only.
  static const dark = AppColors(
    background: Color(0xFF101114),
    surface: Color(0xFF1B1D22),
    primary: Color(0xFF82A7FF),
    onPrimary: Color(0xFF0B1B45),
    text: Color(0xFFF2F3F5),
    textMuted: Color(0xFFA3A9B4),
    divider: Color(0xFF2B2E35),
    error: Color(0xFFF2B8B5),
  );

  /// The page behind everything.
  final Color background;

  /// Cards, sheets, fields: what sits on [background].
  final Color surface;

  /// The main action and what is selected.
  final Color primary;

  /// Text and icons on [primary].
  final Color onPrimary;

  /// Body text.
  final Color text;

  /// Secondary text: captions, hints, disabled labels.
  final Color textMuted;

  /// Lines between rows and around fields.
  final Color divider;

  /// Error text and the outline of a field that failed.
  final Color error;

  /// Every token, in declaration order.
  List<Color> get values => [
    background,
    surface,
    primary,
    onPrimary,
    text,
    textMuted,
    divider,
    error,
  ];

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? primary,
    Color? onPrimary,
    Color? text,
    Color? textMuted,
    Color? divider,
    Color? error,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      divider: divider ?? this.divider,
      error: error ?? this.error,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color from, Color to) => Color.lerp(from, to, t) ?? to;
    return AppColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      divider: mix(divider, other.divider),
      error: mix(error, other.error),
    );
  }
}
