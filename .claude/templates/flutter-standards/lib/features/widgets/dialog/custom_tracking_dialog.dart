// lib/features/widgets/dialog/custom_tracking_dialog.dart
import 'package:flutter/material.dart';

/// A generic "pre-permission" / consent-style dialog.
///
/// In the source project this was shown right before the iOS App Tracking
/// Transparency (ATT) prompt to explain why tracking was requested. The
/// tracking SDK call has been intentionally removed for the template — wire
/// the real consent/permission request into [onContinue].
///
/// Example:
/// ```dart
/// await showCustomTrackingDialog(
///   context,
///   onContinue: () async {
///     // TODO(template): trigger your real consent / permission request here,
///     //   e.g. AppTrackingTransparency.requestTrackingAuthorization().
///   },
/// );
/// ```
Future<void> showCustomTrackingDialog(
  BuildContext context, {
  String title = 'Our app wants to stay free for you',
  String message =
      'Ads help support our business. Tap "Allow" on the next screen to '
      'give permission to show ads that are more relevant to you.',
  String continueLabel = 'Continue',
  VoidCallback? onContinue,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        titlePadding: const EdgeInsets.only(left: 42, top: 35, right: 42),
        contentPadding: const EdgeInsets.only(top: 25, left: 35, right: 35),
        actionsPadding: const EdgeInsets.symmetric(
          horizontal: 35,
          vertical: 38,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.0),
        ),
        title: Text(
          title,
          textAlign: TextAlign.center,
          // TODO(template): swap to AppStyleHelper / AppColors once generated.
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
        ),
        content: Text(
          message,
          // TODO(template): swap to AppStyleHelper / AppColors once generated.
          style: const TextStyle(fontSize: 18, color: Color(0xFF3C4043)),
          textAlign: TextAlign.center,
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                alignment: Alignment.center,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                backgroundColor: const Color(0xFF1967D2),
              ),
              onPressed: () {
                Navigator.pop(context);
                // TODO(template): replace with your real consent / tracking
                //   permission request (ATT, ad consent, analytics opt-in…).
                onContinue?.call();
              },
              child: Text(
                continueLabel,
                textAlign: TextAlign.center,
                // TODO(template): swap to AppStyleHelper once generated.
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
