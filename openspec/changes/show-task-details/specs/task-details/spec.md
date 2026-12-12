## ADDED Requirements

### Requirement: Read a task’s title and notes

TaskPing SHALL provide a separate Details button for visible tasks that have nonempty notes.

#### Scenario: Open task details

- **WHEN** the user selects Details on a task row in the menu
- **THEN** TaskPing shows the full title and the notes, preserving line breaks and allowing long notes to scroll
- **AND** opening or closing Details does not change completion state

#### Scenario: Task has no notes

- **WHEN** the task has empty, whitespace-only, or absent notes
- **THEN** the task row has no Details button
