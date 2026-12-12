## ADDED Requirements

### Requirement: Show incomplete tasks dated before today

TaskPing SHALL show incomplete tasks whose Google Tasks API date is earlier than the current local date in an Overdue section.

#### Scenario: Display overdue tasks on refresh

- **WHEN** TaskPing refreshes a signed-in account that has incomplete tasks dated before today
- **THEN** the menu lists those tasks in Overdue and today’s tasks in Open
- **AND** future, undated, and completed tasks do not appear in Overdue

#### Scenario: Expand or complete overdue tasks

- **WHEN** the user expands the menu or toggles an overdue task
- **THEN** the overdue section follows the existing row limit and completion interactions

#### Scenario: Check today's reminders

- **WHEN** the reminder scheduler checks the open task list
- **THEN** overdue tasks do not join today’s reminders
