# Design

The menu and Settings scene share the expanded-list limit in UserDefaults. The preview shows up to five tasks. Expansion lays out up to the configured limit or the window's current visible screen height, whichever fits fewer rows.

Launch at login reflects the status of the main application in ServiceManagement. Changing it requires an explicit toggle in Settings.

Reminders use the existing 09:00 and 20:00 local defaults. The running app refreshes today's tasks, then delivers one reminder per slot within a 15-minute window. The chosen style controls the system sound, macOS notification banner, or both. Selecting a banner style in Settings can request notification permission. Testing the banner style uses an in-app alert, so the preview works before macOS grants scheduled-notification permission. Per-task schedules, repeated prompting, and acknowledgment remain separate.
