# Tasks

- [x] Review and approve the `settings-app-version` specification (人审①).
- [x] Add unit tests for app version formatting and localization fallback in `Tests/TaskPingTests/TaskPingTests.swift`, and confirm Red state before implementation (人审②待人工复核).
- [x] Configure `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `TaskPing.xcodeproj/project.pbxproj` and `CFBundleShortVersionString` / `CFBundleVersion` in `TaskPing/Resources/Info.plist`.
- [x] Implement the testable version formatter and add the localized `About` / `Version` section to `TaskPing/TaskPingSettings.swift` and `TaskPing/zh-Hans.lproj/Localizable.strings`.
- [x] Complete live UI check in the built `TaskPing.app` and user authorization to commit and push to `origin/main` (独立代码审查未单独执行).
