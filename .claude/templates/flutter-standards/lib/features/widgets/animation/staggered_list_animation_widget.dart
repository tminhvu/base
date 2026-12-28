// lib/features/widgets/animation/staggered_list_animation_widget.dart
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

/// A reusable widget that animates a list item sliding up and fading in
/// with a staggered delay based on its index.
///
/// **Replays animation** when the page becomes visible again after a pop.
///
/// Example:
/// ```dart
/// ListView.builder(
///   itemCount: items.length,
///   itemBuilder: (context, index) {
///     return StaggeredListAnimationWidget(
///       index: index,
///       child: ListTile(title: Text(items[index])),
///     );
///   },
/// )
/// ```
class StaggeredListAnimationWidget extends StatefulWidget {
  const StaggeredListAnimationWidget({
    super.key,
    required this.index,
    required this.child,
    this.baseDelay = const Duration(milliseconds: 400),
    this.staggerDelay = const Duration(milliseconds: 100),
    this.slideOffset = 30.0,
    this.curve = Curves.easeOutCubic,
    this.direction = AxisDirection.up,
  });

  /// The index of this item in the list (used to calculate stagger delay).
  final int index;

  /// The child widget to animate.
  final Widget child;

  /// Base duration of the animation.
  final Duration baseDelay;

  /// Additional delay per index for the stagger effect.
  final Duration staggerDelay;

  /// The initial offset in pixels for the slide effect.
  final double slideOffset;

  /// The animation curve.
  final Curve curve;

  /// The direction the item slides in from.
  final AxisDirection direction;

  @override
  State<StaggeredListAnimationWidget> createState() =>
      _StaggeredListAnimationWidgetState();
}

class _StaggeredListAnimationWidgetState
    extends State<StaggeredListAnimationWidget>
    with SingleTickerProviderStateMixin, AutoRouteAwareStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  bool _wasHidden = false;

  @override
  void initState() {
    super.initState();

    final totalDuration = Duration(
      milliseconds:
          widget.baseDelay.inMilliseconds +
          (widget.index * widget.staggerDelay.inMilliseconds),
    );

    _controller = AnimationController(vsync: this, duration: totalDuration);

    _animation = CurvedAnimation(parent: _controller, curve: widget.curve);

    _controller.forward();
  }

  @override
  void didPopNext() {
    super.didPopNext();
    _replayAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.of(context);
    if (!isVisible) {
      _wasHidden = true;
    } else if (_wasHidden) {
      _wasHidden = false;
      _replayAnimation();
    }
  }

  void _replayAnimation() {
    _controller.reset();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final value = _animation.value;
        final offset = _calculateOffset(value);

        return Transform.translate(
          offset: offset,
          child: Opacity(opacity: value, child: child),
        );
      },
      child: widget.child,
    );
  }

  Offset _calculateOffset(double value) {
    final remaining = widget.slideOffset * (1 - value);

    switch (widget.direction) {
      case AxisDirection.up:
        return Offset(0, remaining);
      case AxisDirection.down:
        return Offset(0, -remaining);
      case AxisDirection.left:
        return Offset(remaining, 0);
      case AxisDirection.right:
        return Offset(-remaining, 0);
    }
  }
}
