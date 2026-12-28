# Firebase — dev flavor

Drop the `google-services.json` downloaded from the **dev** Firebase project
here (Project settings → Your apps → Android → download). Its
`package_name` must match the dev applicationId (`<applicationId>.dev`).

The Google Services Gradle plugin fails the build until this file exists.
