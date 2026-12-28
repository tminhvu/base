---
paths:
  - "lib/features/**/presentation/**"
  - "lib/features/widgets/**"
---
# UI conventions (apps built on the base)

- SVG assets (`flutter_svg` + `ColorFilter.mode`) over `Icon(Icons.x)` unless
  asked.
- One color token per semantic intent — don't reuse a token just because the
  hex matches. The tokens are `AppColors` (`lib/core/theme/app_colors.dart`),
  with a light and a dark value each; a widget reads `context.colors.<token>`.
- Colors and text styles come from the theme, not hard-coded values.
- A cubit method that a tap starts runs inside `runExclusive`, so a second tap
  while the first is out does nothing.
- Error text comes from the cubit state, which `showFailure` filled with the
  localized text of the failure's kind — a widget never builds its own text
  from a `Failure`.
- The app follows the phone's text size up to 200% (`appTextScaler`); check a
  screen at 130% and 200%.
