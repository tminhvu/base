# Firebase — dev flavor

Drop the `google-services.json` downloaded from the **dev** Firebase project
here (Project settings → Your apps → Android → download). Its
`package_name` must match the dev applicationId (`<applicationId>.dev`).

Until this file exists the dev app is built without Firebase, with a warning.
