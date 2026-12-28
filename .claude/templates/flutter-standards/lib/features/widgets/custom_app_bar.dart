// lib/features/widgets/custom_app_bar.dart
import 'package:flutter/material.dart';

import 'animation/slide_fade_animation_widget.dart';

/// A generic three-slot app bar (left / center / right) whose contents slide
/// and fade in. Implements [PreferredSizeWidget] so it drops straight into
/// `Scaffold.appBar`.
///
/// Example:
/// ```dart
/// Scaffold(
///   appBar: CustomAppBar(
///     left: BackButton(),
///     center: Text('Title'),
///     right: IconButton(icon: Icon(Icons.settings), onPressed: () {}),
///   ),
/// )
/// ```
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppBar({
    super.key,
    this.left,
    this.center,
    this.right,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.height = kToolbarHeight,
    this.backgroundColor,
    this.centerTitle = true,
  });

  final Widget? left;
  final Widget? center;
  final Widget? right;
  final EdgeInsetsGeometry padding;
  final double height;
  final Color? backgroundColor;
  final bool centerTitle;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor ?? Theme.of(context).appBarTheme.backgroundColor,
      elevation: 0,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: height,
          padding: padding,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SlideFadeAnimationWidget(
                  curve: Curves.slowMiddle,
                  direction: SlideFadeDirection.fromRight,
                  child: left ?? const SizedBox(),
                ),
              ),
              Align(
                child: SlideFadeAnimationWidget(
                  curve: Curves.slowMiddle,
                  direction: SlideFadeDirection.fromRight,
                  child: center ?? const SizedBox(),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SlideFadeAnimationWidget(
                  curve: Curves.slowMiddle,
                  direction: SlideFadeDirection.fromRight,
                  child: right ?? const SizedBox(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
