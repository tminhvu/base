# Firebase — dev flavor (iOS)

Drop the `GoogleService-Info.plist` downloaded from the **dev** Firebase
project here. Its `BUNDLE_ID` must match `PRODUCT_BUNDLE_IDENTIFIER` in
`ios/Flutter/*-dev.xcconfig`. Until this file exists the "Copy Firebase
GoogleService-Info.plist" build phase warns, and the dev app is built without
Firebase.
