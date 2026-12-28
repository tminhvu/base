// lib/features/widgets/dialog/default_dialog.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/shared/extension/build_context_extension.dart';
import '../../../core/shared/extension/number_utils_extension.dart';
import '../../../core/shared/utils/style_helper.dart';
import '../../../gen/gens.dart';
import '../animation/gentle_expand_animation_no_pop_widget.dart';
import '../animation/staggered_list_animation_no_pop_widget.dart';

/// A reusable, lightly-animated content dialog: optional title, arbitrary
/// content, and a single confirm button.
///
/// Example:
/// ```dart
/// showDialog(
///   context: context,
///   builder: (_) => DefaultDialog(
///     titleWidget: Text('Delete item?'),
///     content: Text('This cannot be undone.'),
///     buttonText: 'Delete',
///     onButtonPressed: () => Navigator.pop(context),
///   ),
/// );
/// ```
class DefaultDialog extends StatelessWidget {
  const DefaultDialog({
    super.key,
    required this.content,
    this.titleWidget,
    this.buttonText = 'OK',
    this.onButtonPressed,
  });

  final Widget? titleWidget;
  final Widget content;
  final String buttonText;
  final VoidCallback? onButtonPressed;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: context.defaultPadding,
      shape: RoundedRectangleBorder(borderRadius: context.cardBorderRadius),
      // TODO(template): swap to AppColors.<token> once a white token exists.
      backgroundColor: Colors.white,
      child: Padding(
        padding: context.defaultPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (titleWidget != null) ...[
              StaggeredListAnimationNoPopWidget(
                index: 1,
                staggerDelay: const Duration(milliseconds: 150),
                direction: AxisDirection.left,
                child: titleWidget!,
              ),
              16.vSpace,
            ],
            content,
            20.vSpace,
            GentleExpandAnimationNoPopWidget(
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.w),
                width: double.infinity,
                height: 40.h,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.mainColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: context.cardRadius,
                    ),
                  ),
                  onPressed: onButtonPressed,
                  child: Text(
                    buttonText,
                    style: AppStyleHelper.styleSemiBold.semiBold.s14.whiteColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
