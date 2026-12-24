# Display App Software Version in Settings

Add an About section to the Settings window displaying the current TaskPing software version read from the app bundle metadata (`CFBundleShortVersionString` and `CFBundleVersion`).

Configure `MARKETING_VERSION` (`0.2.0`) and `CURRENT_PROJECT_VERSION` (`1`) in `TaskPing.xcodeproj` and wire them into `TaskPing/Resources/Info.plist`, so built `.app` bundles always carry real version metadata. Support both English and Simplified Chinese labels, allow selecting/copying the version string, and fall back gracefully when bundle version keys are absent (such as bare SwiftPM executions).
