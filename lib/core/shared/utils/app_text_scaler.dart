// lib/core/shared/utils/app_text_scaler.dart
//
// The app's text scale: the size the user chose in the phone's settings,
// capped at 200% (the accessibility target shared by the team's apps, WCAG
// 2.1 AA "resize text"). Below 100% is kept as chosen. Turning the phone's
// text size off (`TextScaler.noScaling`) fails that target.
//
// Consumed by the MaterialApp builder in lib/app.dart.

import 'package:flutter/widgets.dart';

/// Largest text scale the app follows: 200% of the base size.
const double maxAppTextScale = 2.0;

/// [system] (the phone's text scale), capped at [maxAppTextScale].
TextScaler appTextScaler(TextScaler system) =>
    system.clamp(maxScaleFactor: maxAppTextScale);
