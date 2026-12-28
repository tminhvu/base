// lib/features/widgets/custom_snackbar_widget.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/shared/extension/number_utils_extension.dart';
import '../../core/shared/utils/style_helper.dart';

/// The content body for an app snackbar: an optional leading image followed by
/// a single-line message. Designed to be used as a [SnackBar.content] child
/// (see `SnackBarHelper`).
///
/// Example:
/// ```dart
/// SnackBar(
///   content: CustomSnackBarWidget(message: 'Saved!'),
/// )
/// ```
class CustomSnackBarWidget extends StatelessWidget {
  const CustomSnackBarWidget({
    super.key,
    required this.message,
    this.assetPath,
    this.textStyle,
  });

  final String message;

  /// Optional leading image asset. When null, no leading image is shown.
  // TODO(template): pass AppAssets.<png>.path once your assets are generated.
  final String? assetPath;

  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (assetPath != null) ...[
          Image.asset(
            assetPath!,
            width: 24.w,
            height: 24.w,
            fit: BoxFit.contain,
          ),
          8.hSpace,
        ],
        Flexible(
          child: Text(
            message,
            style: textStyle ?? AppStyleHelper.styleMedium.medium.s12.mainColor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
