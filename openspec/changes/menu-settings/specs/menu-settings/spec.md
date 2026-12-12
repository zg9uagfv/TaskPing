## ADDED Requirements

### Requirement: Configure startup and reminders

TaskPing SHALL offer launch at login, reminder style, and an expanded-list limit in Settings.

#### Scenario: Bring Settings forward from the menu bar

- **WHEN** the user selects the gear while another application is in front
- **THEN** the Settings panel appears in front of normal windows and accepts keyboard focus
- **AND** closing and reopening Settings produces the same result

#### Scenario: Change launch at login

- **WHEN** the user changes launch at login
- **THEN** TaskPing requests the change through macOS and displays the system's resulting registration state

#### Scenario: Select reminder delivery

- **WHEN** the user selects sound, pop-up, or both
- **THEN** TaskPing persists the choice and uses it for preview and scheduled reminders
- **AND** testing a pop-up displays an in-app preview even when macOS notification permission is unavailable

### Requirement: Expand the task list on demand

TaskPing SHALL initially show at most five tasks and expand only when the user selects the disclosure triangle.

#### Scenario: Expand a long list

- **WHEN** the user selects the disclosure triangle with more than five tasks
- **THEN** TaskPing uses the available screen height and the configured limit to size the expanded view
- **AND** remaining tasks are accessible by scrolling

#### Scenario: Configure expanded size

- **WHEN** the user enters an expanded-list limit and commits it
- **THEN** TaskPing limits it to 5–20, persists it, and applies it to the expanded view
- **AND** defaults to 20

#### Scenario: Type or paste a value above the maximum

- **WHEN** the entered number exceeds 20
- **THEN** the field immediately displays 20, including after a paste that is longer than the system integer range
