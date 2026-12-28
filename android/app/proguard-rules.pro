# R8 keep rules for release builds. Debug builds don't minify — every rule
# here exists to fix a RELEASE-ONLY failure mode. Add keep rules for any
# reflection-based SDK you integrate (Gson models, native ad factories…).

## Flutter engine + plugin registry
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }
-keep class io.flutter.embedding.**  { *; }
-dontwarn io.flutter.embedding.**

## Play Core (referenced by the Flutter embedding's deferred components)
-dontwarn com.google.android.play.core.**

## flutter_local_notifications — scheduled payloads are serialized with Gson
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
