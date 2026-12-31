# Firebase — prod flavor (iOS)

Drop the `GoogleService-Info.plist` downloaded from the **prod** Firebase
project here. Its `BUNDLE_ID` must match `PRODUCT_BUNDLE_IDENTIFIER` in
`ios/Flutter/*-prod.xcconfig`. The "Copy Firebase GoogleService-Info.plist"
build phase fails every prod build until this file exists.
