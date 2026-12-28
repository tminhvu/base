// lib/core/admob/ads/loading/my_placeholder.dart
import 'package:flutter/material.dart';

/// Grey rounded box used as a shimmer placeholder block.
class MyPlaceholder extends Container {
  MyPlaceholder({super.key, super.width, super.height});

  @override
  Decoration? get decoration => BoxDecoration(
    color: Colors.grey.withOpacity(0.2),
    borderRadius: BorderRadius.circular(10),
  );
}
