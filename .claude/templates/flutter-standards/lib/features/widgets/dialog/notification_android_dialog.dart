// lib/features/widgets/dialog/notification_android_dialog.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// A generic Android-style "allow notifications" pre-permission dialog with an
/// elastic scale-in animation.
///
/// The original opened the system app-settings page and paused an ad
/// coordinator. Those SDK calls were removed for the template — wire the real
/// permission request into [onAllow] (e.g. `permission_handler`'s
/// `openAppSettings()` / `Permission.notification.request()`).
///
/// Strings are passed in so this stays decoupled from any l10n setup. Swap to
/// `context.l10n.<key>` once your localization keys exist.
class NotificationAndroidDialog extends StatefulWidget {
  const NotificationAndroidDialog({
    super.key,
    required this.message,
    this.allowLabel = 'Allow',
    this.dontAllowLabel = "Don't allow",
    this.icon = const Icon(Icons.notifications_active_outlined, size: 30),
    this.onAllow,
    this.onCancel,
  });

  /// The explanatory message (e.g. "Allow MyApp to send notifications").
  final Widget message;

  /// Label for the primary "allow" button.
  final String allowLabel;

  /// Label for the dismissive "don't allow" button.
  final String dontAllowLabel;

  /// Leading icon. Defaults to a generic notification icon.
  // TODO(template): swap to AppAssets.<svg> once your assets are generated.
  final Widget icon;

  /// Called when the user taps "allow". Trigger the real permission request
  /// here.
  final VoidCallback? onAllow;

  /// Called when the user taps "don't allow".
  final VoidCallback? onCancel;

  @override
  State<NotificationAndroidDialog> createState() =>
      _NotificationAndroidDialogState();
}

class _NotificationAndroidDialogState extends State<NotificationAndroidDialog>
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
          insetPadding: EdgeInsets.symmetric(horizontal: 16.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0.r),
          ),
          elevation: 0.0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 12.0.h, horizontal: 20.0),
            decoration: BoxDecoration(
              // TODO(template): swap to AppColors.<token> once generated.
              color: const Color(0xFFF0F0F2),
              borderRadius: BorderRadius.circular(24.0.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                widget.icon,
                SizedBox(height: 16.0.h),
                widget.message,
                SizedBox(height: 20.0.h),
                _ActionTile(
                  label: widget.allowLabel,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16.r),
                    topRight: Radius.circular(16.r),
                    bottomLeft: Radius.circular(4.r),
                    bottomRight: Radius.circular(4.r),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    // TODO(template): trigger the real notification permission
                    //   request, e.g. openAppSettings() / .request().
                    widget.onAllow?.call();
                  },
                ),
                _ActionTile(
                  label: widget.dontAllowLabel,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(4.r),
                    topRight: Radius.circular(4.r),
                    bottomLeft: Radius.circular(16.r),
                    bottomRight: Radius.circular(16.r),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    widget.onCancel?.call();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.label,
    required this.borderRadius,
    required this.onTap,
  });

  final String label;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        margin: EdgeInsets.symmetric(vertical: 2.h),
        decoration: BoxDecoration(
          // TODO(template): swap to AppColors.<token> once generated.
          color: const Color(0xFFC8E7FD),
          borderRadius: borderRadius,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          // TODO(template): swap to AppStyleHelper once generated.
          style: TextStyle(color: const Color(0xFF050506), fontSize: 15.sp),
        ),
      ),
    );
  }
}
