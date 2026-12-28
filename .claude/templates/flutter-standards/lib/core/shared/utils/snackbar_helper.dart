// lib/core/shared/utils/snackbar_helper.dart

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../features/widgets/custom_snackbar_widget.dart';
import '../extension/build_context_extension.dart';

/// Shows a single floating, rounded snackbar — replacing any visible one.
///
/// The body is rendered by [CustomSnackBarWidget]. [assetPath] is optional:
/// when provided, an image is shown to the left of the message — pass an
/// `AppAssets.<png>.path` once your assets are generated.
// ignore: avoid_classes_with_only_static_members
class SnackBarHelper {
  static void show(
    BuildContext context, {
    required String message,
    String? assetPath,
    Duration duration = const Duration(seconds: 2),
    Color backgroundColor = Colors.black87,
  }) {
    final snackBar = SnackBar(
      duration: duration,
      backgroundColor: Colors.transparent,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.only(bottom: 90.h, left: 16.w, right: 16.w),
      content: Align(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: context.cardRadius,
          ),
          child: CustomSnackBarWidget(
            message: message,
            assetPath: assetPath,
            // Snackbar background is dark — keep the label readable.
            textStyle: const TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }
}
