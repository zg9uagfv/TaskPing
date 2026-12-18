## ADDED Requirements

### Requirement: Reschedule an overdue task

TaskPing SHALL provide a date and reminder time editor for incomplete tasks in Overdue. TaskPing SHALL save the selected local calendar date to Google Tasks and store an explicitly selected reminder time in a recognized `HH:mm` task text tag. TaskPing SHALL present changes only after Google confirms the update.

#### Scenario: Reschedule an overdue task for today

- **WHEN** the user chooses today's date and a reminder time for an overdue task and saves
- **THEN** Google Tasks receives the new date and time tag
- **AND** TaskPing moves the confirmed task to Open and uses the selected time in today's reminder schedule

#### Scenario: Reschedule an overdue task for a later date

- **WHEN** Google confirms an overdue task's new future date and reminder time
- **THEN** the task disappears from Overdue and Open
- **AND** the task remains incomplete and becomes eligible for reminders on the new date

#### Scenario: Update an existing reminder tag

- **GIVEN** the task has a valid reminder tag in its title or notes
- **WHEN** the user chooses a new time and Google confirms the update
- **THEN** TaskPing replaces the effective tag, retaining the other text and the existing title-first priority

#### Scenario: Set a new reminder tag

- **GIVEN** the task has no valid reminder tag
- **WHEN** the user chooses a reminder time and Google confirms the update
- **THEN** TaskPing appends a valid `HH:mm` tag to the title without losing the existing text

#### Scenario: Change the date without changing reminder time

- **WHEN** the user changes only the date and Google confirms the update
- **THEN** TaskPing preserves existing reminder tags or the existing default reminder behavior

#### Scenario: Cancel or fail to save

- **WHEN** the user cancels editing or the update is not confirmed
- **THEN** TaskPing keeps the original visible date and reminder time
- **AND** if saving failed, the user receives an error and can retry

#### Scenario: Complete an overdue task

- **WHEN** the user completes an overdue task and Google confirms the status change
- **THEN** the task appears in Completed and follows the same local-day retention and undo rules as other completions

#### Scenario: Prevent conflicting writes

- **WHEN** the same overdue task is being saved or completed
- **THEN** TaskPing prevents a second conflicting local write until the active operation settles
- **AND** the menu reflects the confirmed task state
