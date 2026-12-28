// lib/core/shared/utils/style_helper.dart

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../gen/gens.dart';

/// Base text styles for the app. Pair with the chainable extensions below,
/// e.g. `AppStyleHelper.styleRegular.bold.s16.mainColor`.
///
/// Colors default to plain [Colors] values; switch each `color:` to an
/// `AppColors.<token>` once your color palette is generated.
mixin AppStyleHelper {
  // TODO(template): replace Colors.black with AppColors.<x> once generated
  static const TextStyle styleBold = TextStyle(
    fontSize: 22,
    fontFamily: AppFonts.font01Bold,
    color: Colors.black,
  );

  static const TextStyle styleSemiBold = TextStyle(
    fontSize: 20,
    fontFamily: AppFonts.font01SemiBold,
    color: Colors.black,
  );

  static const TextStyle styleMedium = TextStyle(
    fontSize: 18,
    fontFamily: AppFonts.font01Medium,
    color: Colors.black,
  );

  static const TextStyle styleRegular = TextStyle(
    fontSize: 16,
    fontFamily: AppFonts.font01Regular,
    color: Colors.black,
  );

  static const TextStyle styleLight = TextStyle(
    fontSize: 14,
    fontFamily: AppFonts.font01Light,
    color: Colors.black,
  );
}

/// Chainable color modifiers.
// TODO(template): point these at AppColors.<x> once colors are generated.
extension TypographiesColor on TextStyle {
  TextStyle get whiteColor => copyWith(color: Colors.white);

  TextStyle get blackColor => copyWith(color: Colors.black);

  TextStyle get mainColor => copyWith(color: Colors.black);

  TextStyle get greyColor => copyWith(color: Colors.grey);

  TextStyle get redColor => copyWith(color: Colors.red);

  TextStyle withColor(Color color) => copyWith(color: color);
}

/// Chainable font-family / weight modifiers.
extension TypographiesWeight on TextStyle {
  TextStyle get bold => copyWith(fontFamily: AppFonts.font01Bold);

  TextStyle get italic => copyWith(fontStyle: FontStyle.italic);

  TextStyle get semiBold => copyWith(fontFamily: AppFonts.font01SemiBold);

  TextStyle get medium => copyWith(fontFamily: AppFonts.font01Medium);

  TextStyle get regular => copyWith(fontFamily: AppFonts.font01Regular);

  TextStyle get light => copyWith(fontFamily: AppFonts.font01Light);

  TextStyle get thin => copyWith(fontWeight: FontWeight.w100);
}

/// Chainable responsive font-size modifiers (`.sp`).
extension TypographiesSize on TextStyle {
  TextStyle get s10 => copyWith(fontSize: 10.sp);

  TextStyle get s12 => copyWith(fontSize: 12.sp);

  TextStyle get s14 => copyWith(fontSize: 14.sp);

  TextStyle get s16 => copyWith(fontSize: 16.sp);

  TextStyle get s18 => copyWith(fontSize: 18.sp);

  TextStyle get s20 => copyWith(fontSize: 20.sp);

  TextStyle get s22 => copyWith(fontSize: 22.sp);

  TextStyle get s24 => copyWith(fontSize: 24.sp);

  TextStyle get s28 => copyWith(fontSize: 28.sp);

  TextStyle get s32 => copyWith(fontSize: 32.sp);

  TextStyle get s40 => copyWith(fontSize: 40.sp);

  TextStyle get s48 => copyWith(fontSize: 48.sp);

  TextStyle get s56 => copyWith(fontSize: 56.sp);

  TextStyle get s72 => copyWith(fontSize: 72.sp);

  TextStyle withSize(double size) => copyWith(fontSize: size.sp);
}

/// Chainable line-height modifiers. The numbers are absolute pixel line
/// heights; they are converted to the multiplier `TextStyle.height` expects
/// using the style's current `fontSize`.
extension TypographiesLineHeight on TextStyle {
  TextStyle _withLineHeight(double lineHeightPx) {
    final size = fontSize;
    if (size == null || size == 0) return this;
    return copyWith(height: lineHeightPx / size);
  }

  TextStyle get h18 => _withLineHeight(18);

  TextStyle get h21 => _withLineHeight(21);

  TextStyle get h24 => _withLineHeight(24);

  TextStyle get h30 => _withLineHeight(30);

  TextStyle get h36 => _withLineHeight(36);
}
