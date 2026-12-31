// lib/core/shared/utils/hidden_navigation_bar.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// [data] without the room an Android phone keeps for its navigation bar. The
/// app hides that bar (`SystemUiMode.immersiveSticky`), and yet the phone still
/// gives its height, 48 where it has three buttons, which would stay an empty
/// band under every page and sheet. A swipe brings the bar back over the
/// content for a moment. The keyboard's room stays, and so does the iPhone's
/// home indicator, which can't be hidden.
MediaQueryData withoutHiddenNavigationBar(MediaQueryData data) =>
    defaultTargetPlatform == TargetPlatform.android
    ? data.copyWith(
        padding: data.padding.copyWith(bottom: 0),
        viewPadding: data.viewPadding.copyWith(bottom: 0),
      )
    : data;
