# Firebase — prod flavor

Drop the `google-services.json` downloaded from the **prod** Firebase project
here (Project settings → Your apps → Android → download). Its
`package_name` must match the prod applicationId.

The Google Services Gradle plugin fails every prod build until this file
exists.
