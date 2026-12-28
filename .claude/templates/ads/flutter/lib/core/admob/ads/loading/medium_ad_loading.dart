// lib/core/admob/ads/loading/medium_ad_loading.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shimmer/shimmer.dart';
import '../ad_enums.dart';
import 'my_placeholder.dart';

/// Shimmer placeholder shaped like a "medium" native ad.
class MyMediumAdLoading extends StatelessWidget {
  const MyMediumAdLoading({super.key, this.buttonPosition});

  final AdButtonPosition? buttonPosition;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.withOpacity(0.2),
        highlightColor: Colors.white.withOpacity(0.2),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (buttonPosition == AdButtonPosition.top) ...[
                MyPlaceholder(width: 1.sw, height: 48),
                const SizedBox(height: 6),
              ],
              Row(
                children: [
                  MyPlaceholder(width: 140, height: 80),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MyPlaceholder(width: double.infinity, height: 10),
                        const SizedBox(height: 5),
                        MyPlaceholder(width: 100, height: 10),
                        const SizedBox(height: 15),
                        MyPlaceholder(width: double.infinity, height: 10),
                        const SizedBox(height: 5),
                        MyPlaceholder(width: 100, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (buttonPosition == AdButtonPosition.bottom)
                Container(
                  width: 1.sw,
                  height: 37,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
