// lib/core/admob/ads/loading/banner_ad_loading.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shimmer/shimmer.dart';
import 'my_placeholder.dart';

/// Shimmer placeholder shaped like a typical banner ad row.
class BannerAdLoading extends StatelessWidget {
  const BannerAdLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.withOpacity(0.2),
      highlightColor: Colors.white.withOpacity(0.2),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            MyPlaceholder(width: 36, height: 36),
            10.horizontalSpace,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  MyPlaceholder(height: 12),
                  const SizedBox(height: 6),
                  MyPlaceholder(width: 100.w, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
