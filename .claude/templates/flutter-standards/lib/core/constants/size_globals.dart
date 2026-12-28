// lib/core/constants/size_globals.dart
// ignore_for_file: non_constant_identifier_names, constant_identifier_names

import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Responsive font-size scale (`.sp`). Values are resolved lazily after
/// `ScreenUtilInit` has run, so reference them inside widget builds.
class GlobalFontSize {
  GlobalFontSize._();

  static double textSize_S06 = 06.0.sp;
  static double textSize_S08 = 08.0.sp;
  static double textSize_S10 = 10.0.sp;
  static double textSize_S12 = 12.0.sp;
  static double textSize_S14 = 14.0.sp;
  static double textSize_S16 = 16.0.sp;
  static double textSize_S18 = 18.0.sp;
  static double textSize_S20 = 20.0.sp;
  static double textSize_S22 = 22.0.sp;
  static double textSize_S24 = 24.0.sp;
  static double textSize_S26 = 26.0.sp;
  static double textSize_S28 = 28.0.sp;
  static double textSize_s30 = 30.0.sp;
  static double textSize_s32 = 32.0.sp;
  static double textSize_s36 = 36.0.sp;
  static double textSize_s40 = 40.0.sp;
  static double textSize_s48 = 48.0.sp;
  static double textSize_s56 = 56.0.sp;
}

/// Responsive horizontal spacing scale (`.w`).
class GlobalHorizontalSize {
  GlobalHorizontalSize._();

  static double size_8 = 8.0.w;
  static double size_10 = 10.0.w;
  static double size_12 = 12.0.w;
  static double size_14 = 14.0.w;
  static double size_16 = 16.0.w;
  static double size_18 = 18.0.w;
}

/// Responsive vertical spacing scale (`.h`).
class GlobalVerticalSize {
  GlobalVerticalSize._();

  static double size_8 = 8.0.h;
  static double size_10 = 10.0.h;
  static double size_12 = 12.0.h;
  static double size_14 = 14.0.h;
  static double size_16 = 16.0.h;
  static double size_18 = 18.0.h;
}

/// Responsive corner-radius scale (`.r`).
class GlobalRadiusSize {
  GlobalRadiusSize._();

  static double size_10 = 10.0.r;
  static double size_20 = 20.0.r;
}
