## ADDED Requirements

### Requirement: Display app software version in Settings

TaskPing SHALL display its software version in an About section of the Settings window, formatted from the bundle's marketing version (`CFBundleShortVersionString`) and build number (`CFBundleVersion`).

#### Scenario: Display version and build number from app bundle

- **WHEN** the user opens Settings in a built `TaskPing.app` bundle containing both `CFBundleShortVersionString` (for example `0.2.0`) and `CFBundleVersion` (for example `1`)
- **THEN** the About section displays the formatted version as `<shortVersion> (<build>)` (for example `0.2.0 (1)`)
- **AND** the version text is selectable for copying

#### Scenario: Display marketing version without build number

- **WHEN** `CFBundleShortVersionString` is present and `CFBundleVersion` is absent or blank
- **THEN** TaskPing displays `<shortVersion>` without empty parentheses

#### Scenario: Fall back when bundle version metadata is unavailable

- **WHEN** both `CFBundleShortVersionString` and `CFBundleVersion` are absent or blank (for example in a bare SwiftPM executable without an app bundle)
- **THEN** TaskPing displays the localized fallback text (`Unknown` in English, `未知` in Simplified Chinese)

#### Scenario: Localize About section labels

- **WHEN** the user switches the interface language between English and Simplified Chinese in Settings
- **THEN** the section header (`About` / `关于`), row label (`Version` / `版本`), and fallback text (`Unknown` / `未知`) update immediately without restarting
