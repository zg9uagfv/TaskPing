## ADDED Requirements

### Requirement: Switch the TaskPing interface language

TaskPing SHALL offer Simplified Chinese and English in a language picker in Settings.

#### Scenario: Switch languages in Settings

- **WHEN** the user selects either language
- **THEN** TaskPing updates app-owned strings in Settings, the task menu, and task details without restarting
- **AND** app-owned task states, reminder messages, help, and accessibility labels use the selected language
- **AND** Google Tasks titles and notes retain their original text

#### Scenario: Restore a language preference

- **WHEN** TaskPing launches again
- **THEN** it restores the last selected language
- **AND** an absent or unrecognized preference uses English

### Requirement: Preserve usable layout across languages

TaskPing SHALL preserve legible text and access to controls in either language.

#### Scenario: View Chinese tasks and settings at the current menu sizes

- **WHEN** the user selects Simplified Chinese and opens the task list or Settings
- **THEN** section names, action buttons, settings labels, and help text fit or wrap within the existing window widths
- **AND** Settings can scroll if the translated content exceeds its available height
- **AND** long task titles in the list leave the completion and details controls available

#### Scenario: Read long task details and switch back to English

- **WHEN** the user opens a long Chinese title and multiline notes in the details view or switches back to English
- **THEN** the details view remains scrollable, its back action remains visible, and the English interface retains its existing layout
