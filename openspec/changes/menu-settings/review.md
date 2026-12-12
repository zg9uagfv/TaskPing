# Review

The candidate adds menu Settings, five-row preview, and limited expansion. It covers the two existing default reminder times and leaves the reminder escalation workflow open.

Formal approvals and independent review are pending. Do not infer a real macOS login or notification acceptance from a build or unit test.

## Verification

- SwiftPM and Xcode each passed 13 tests, including the local-time reminder-window boundary test. Xcode result: `/private/tmp/taskping-settings-final-tests.xcresult`.
- The running menu opened TaskPing Settings from the gear. The window showed the macOS login control, reminder style picker, reminder test action, and an expanded-row limit of 20.
- The notification permission message was visible for the selected pop-up style. Actual scheduled banner and sound delivery, and launching after logging out and back in, remain pending.

## Settings control follow-up

- The running Settings window exposes an editable expanded-list limit. Return, leaving the field, or closing the window applies the value within 5–20.
- The actual window screenshot showed only the red close control. Its accessibility tree omitted the minimize and zoom controls.
- Selecting Test reminder with Sound and pop-up displayed the in-app reminder alert while the macOS notification-permission message remained visible. Speaker output was not measured.
- SwiftPM and Xcode each passed 13 tests. Xcode result: `/private/tmp/taskping-settings-controls-tests.xcresult`.

## Immediate input cap

The field normalizes input as it changes and displays 20 immediately when the entered number exceeds the maximum. The new regression covers a normal value, an above-limit number, and a paste longer than the integer range. SwiftPM and Xcode each passed 14 tests. Xcode result: `/private/tmp/taskping-page-limit-tests.xcresult`.

## AppKit settings window follow-up

The pending candidate routes the gear to an AppKit-owned settings window. It is based on `fe55936` with these working-tree blobs:

- `TaskPing/ContentView.swift` (`b489a1abdef7a54d5dd568baffbc05b7f462ccfe`)
- `TaskPing/TaskPingApp.swift` (`1969133ca32321a5c32bdd33e8e1137ba6e7510e`)
- `TaskPing/SettingsWindow.swift` (`c536379cd2b9335e11ea190f9a8146af282148db`)

On macOS 27.0.1, `swift test --scratch-path /private/tmp/taskping-settings-window-swiftpm` and Xcode's Debug test action each exited 0 with 14 tests passing. The Xcode result is `/private/tmp/taskping-settings-window-retry.xcresult`. The strict OpenSpec check for `menu-settings` and `git diff --check` also exited 0.

An AppKit smoke test called the candidate's window controller directly with a placeholder settings view. The first open produced an active key window and closing restored accessory mode. When the test reopened 200 ms after closing, the new window was visible but the app was inactive and had no key window at the 400 ms check. Two open and close cycles passed with a 1-second pause after closing and a 2-second check after opening. The built app was running, but desktop automation timed out while attaching to its menu bar item. The gear path and rapid reopening in the full app still need verification.

Approvals ①–③ and independent review remain pending. The earlier login-item and scheduled notification acceptance also remain open.

## Settings foreground fix

- Scope and status: The user reported that the gear opened Settings behind other windows. Settings now opens in a nonactivating AppKit panel and the fixed build was launched locally.
- Candidate: Settings controller blob `84d1510b21a0098738852678ed6eda9255ee7797` in `TaskPing/SettingsWindow.swift`. The candidate also includes the pending reminder and overdue changes.
- Verification: SwiftPM and Xcode each passed 17 tests. Xcode result: `/private/tmp/taskping-settings-panel.xcresult`. A desktop smoke test ran the production panel controller with a placeholder settings view. The panel received keyboard focus and was above other normal windows in five consecutive open/close cycles, with 200 ms between closing and reopening. The live menu-bar gear check is pending.
- Approvals: Formal approvals and independent review remain pending. The local installation does not include the project’s `poteto-mode` skill.
