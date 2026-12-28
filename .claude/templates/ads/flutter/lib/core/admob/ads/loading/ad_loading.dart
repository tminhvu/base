// lib/core/admob/ads/loading/ad_loading.dart
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Generic full-bleed shimmer block used as an ad loading placeholder.
class AdLoading extends StatelessWidget {
  const AdLoading({super.key, this.width, this.height, this.padding});

  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: height,
      padding: padding,
      child: Shimmer.fromColors(
        period: const Duration(milliseconds: 500),
        baseColor: Colors.grey.withOpacity(0.2),
        highlightColor: Colors.white.withOpacity(0.2),
        child: const ColoredBox(color: Colors.white),
      ),
    );
  }
}
