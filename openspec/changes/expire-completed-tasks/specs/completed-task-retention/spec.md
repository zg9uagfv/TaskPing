## ADDED Requirements

### Requirement: Retain locally completed tasks for the current local day

TaskPing SHALL display locally completed tasks and offer undo only during the local calendar day on which Google confirms completion in the current app session. TaskPing SHALL use the completion date regardless of the task's due date.

#### Scenario: Same-day completion and undo

- **WHEN** Google confirms a local completion during the current local day
- **THEN** the task appears in Completed and is available for undo during that day

#### Scenario: Expiration at the next local day

- **GIVEN** a task was completed locally on an earlier local day
- **WHEN** the menu is opened, the app wakes, or the visible menu updates after the date changes
- **THEN** the task is absent from Completed and no new undo action is available
- **AND** the task remains completed in Google Tasks
- **AND** expiry requires no network connection

#### Scenario: Tasks with different completion days

- **GIVEN** a task was completed yesterday and another task is completed today
- **WHEN** the menu displays Completed
- **THEN** only today's completion appears, even if that task was overdue before completion

#### Scenario: Undo in progress during expiration

- **GIVEN** a user started undo before the date changed
- **WHEN** the date changes before Google confirms or rejects the write
- **THEN** TaskPing continues processing that write and removes the expired completed row
- **AND** a successful undo restores the task to its applicable open or overdue section
- **AND** a failed undo leaves the task completed without offering a new undo action in the expired row
