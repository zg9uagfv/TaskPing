## ADDED Requirements

### Requirement: Select a TaskPing theme

TaskPing SHALL offer System, Light, Midnight, Forest, and Sunset in the Appearance section of Settings.

#### Scenario: Change theme

- **WHEN** the user selects a theme
- **THEN** the selection immediately applies to the task menu, task details, and Settings
- **AND** the user can still read text and use controls in light and dark appearances

#### Scenario: Restore a saved theme

- **WHEN** TaskPing launches again
- **THEN** it restores the last selected theme
- **AND** a missing or unrecognized selection uses System

#### Scenario: Follow the macOS appearance

- **WHEN** the macOS appearance changes with System, Forest, or Sunset selected
- **THEN** TaskPing updates the theme to match the system’s light or dark appearance
