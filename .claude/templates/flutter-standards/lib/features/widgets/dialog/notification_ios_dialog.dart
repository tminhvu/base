// lib/features/widgets/dialog/notification_ios_dialog.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// A generic iOS-style "allow notifications" alert with an elastic scale-in
/// animation and the classic two side-by-side actions.
///
/// The original opened the system app-settings page and paused an ad
/// coordinator. Those SDK calls were removed for the template — wire the real
/// permission request into [onAllow] (e.g. `permission_handler`'s
/// `openAppSettings()` / `Permission.notification.request()`).
class NotificationIosDialog extends StatefulWidget {
  const NotificationIosDialog({
    super.key,
    required this.title,
    required this.message,
    this.allowLabel = 'Allow',
    this.dontAllowLabel = "Don't Allow",
    this.onAllow,
    this.onCancel,
  });

  /// Bold title line (e.g. '"MyApp" Would Like to Send You Notifications').
  final String title;

  /// Secondary explanatory message.
  final String message;

  /// Label for the affirmative action.
  final String allowLabel;

  /// Label for the dismissive action.
  final String dontAllowLabel;

  /// Called when the user taps "Allow". Trigger the real request here.
  final VoidCallback? onAllow;

  /// Called when the user taps "Don't Allow".
  final VoidCallback? onCancel;

  @override
  State<NotificationIosDialog> createState() => _NotificationIosDialogState();
}

class _NotificationIosDialogState extends State<NotificationIosDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: PopScope(
        canPop: false,
        child: Dialog(
          insetPadding: EdgeInsets.symmetric(horizontal: 50.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0.r),
          ),
          elevation: 0.0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: EdgeInsets.only(top: 18.0.h),
            decoration: BoxDecoration(
              // TODO(template): swap to AppColors.<token> once generated.
              color: const Color(0xFFF0F0F2),
              borderRadius: BorderRadius.circular(16.0.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.only(left: 18.0.w, right: 18.0.w),
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    // TODO(template): swap to AppStyleHelper once generated.
                    style: TextStyle(
                      color: const Color(0xFF050506),
                      fontWeight: FontWeight.bold,
                      fontSize: 16.sp,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(
                    top: 7.h,
                    left: 18.0.w,
                    right: 18.0.w,
                  ),
                  child: Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    // TODO(template): swap to AppStyleHelper once generated.
                    style: TextStyle(
                      color: const Color(0xFF050506),
                      fontSize: 12.sp,
                    ),
                  ),
                ),
                SizedBox(height: 18.0.h),
                Row(
                  children: [
                    Expanded(
                      child: _IosActionButton(
                        label: widget.dontAllowLabel,
                        border: Border(
                          top: BorderSide(
                            color: Colors.black.withValues(alpha: 0.24),
                            width: 1.0.r,
                          ),
                          right: BorderSide(
                            color: Colors.black.withValues(alpha: 0.24),
                            width: 1.0.r,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onCancel?.call();
                        },
                      ),
                    ),
                    Expanded(
                      child: _IosActionButton(
                        label: widget.allowLabel,
                        border: Border(
                          top: BorderSide(
                            color: Colors.black.withValues(alpha: 0.24),
                            width: 1.0.r,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          // TODO(template): trigger the real notification
                          //   permission request here.
                          widget.onAllow?.call();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IosActionButton extends StatelessWidget {
  const _IosActionButton({
    required this.label,
    required this.border,
    required this.onTap,
  });

  final String label;
  final Border border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        decoration: BoxDecoration(border: border),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            // TODO(template): swap to AppColors.<token> once generated.
            color: const Color(0xFF007AFF),
            fontSize: 15.sp,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
