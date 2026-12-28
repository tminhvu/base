// lib/features/widgets/anti_spam_button_widget.dart
import 'package:flutter/material.dart';

/// Wraps any [child] and debounces taps: while [onPressed] is running (and for
/// [cooldown] afterwards) further taps are ignored. Prevents double-submits.
///
/// Example:
/// ```dart
/// AntiSpamButtonWidget(
///   onPressed: () async => await submitForm(),
///   child: const ElevatedButton(onPressed: null, child: Text('Submit')),
/// )
/// ```
class AntiSpamButtonWidget extends StatefulWidget {
  const AntiSpamButtonWidget({
    super.key,
    required this.onPressed,
    required this.child,
    this.cooldown = const Duration(milliseconds: 1000),
  });

  final Future<void> Function() onPressed;
  final Duration cooldown;
  final Widget child;

  @override
  State<AntiSpamButtonWidget> createState() => _AntiSpamButtonWidgetState();
}

class _AntiSpamButtonWidgetState extends State<AntiSpamButtonWidget> {
  bool _isLocked = false;

  Future<void> _handleTap() async {
    if (_isLocked) return;

    setState(() => _isLocked = true);

    try {
      await widget.onPressed();
    } finally {
      Future.delayed(widget.cooldown, () {
        if (mounted) {
          setState(() => _isLocked = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _isLocked ? null : _handleTap,
      child: widget.child,
    );
  }
}
