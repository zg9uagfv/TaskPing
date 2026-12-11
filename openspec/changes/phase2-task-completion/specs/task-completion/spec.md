# Spec Delta

## Purpose

This capability lets a signed-in user complete today's tasks from the TaskPing menu bar and undo a completion made in the current session, with both actions confirmed by Google Tasks.

## ADDED Requirements

### Requirement: Complete a task from the menu bar

TaskPing SHALL let a user mark an incomplete task due today as completed and SHALL confirm the change with Google Tasks before presenting it as complete.

#### Scenario: Successful completion

- **WHEN** the user selects the completion action for a task shown in today's list
- **THEN** TaskPing writes `status=completed` to that task in its Google Tasks list
- **AND** removes the task from today's list only after Google confirms the write

#### Scenario: Completion write fails

- **WHEN** the completion write cannot be confirmed because of a network or API failure
- **THEN** the task remains in today's list with a visible failure state and a retry action
- **AND** TaskPing does not present the local change as a completed remote task

#### Scenario: Repeated completion action

- **WHEN** the completion action is selected again while the first write is still in progress or after it succeeded
- **THEN** TaskPing sends no additional completion write for that task

### Requirement: Undo a local completion

TaskPing SHALL let a user reverse a completion that was made locally in the current app session and SHALL confirm the reversal with Google Tasks.

#### Scenario: Successful undo

- **WHEN** the user selects undo for a task completed locally in the current session
- **THEN** TaskPing writes `status=needsAction` to that task
- **AND** restores it to today's list after Google confirms the write
- **AND** offers no further undo for that completion

#### Scenario: Undo write fails

- **WHEN** the undo write cannot be confirmed
- **THEN** the task stays out of today's list with a visible failure state and a retry action
- **AND** TaskPing does not claim the task is incomplete on Google Tasks

#### Scenario: Undo is unavailable after restart

- **WHEN** the app restarts or the completion was not made in the current session
- **THEN** TaskPing offers no undo action for that task

### Requirement: Recover from expired authorization during writeback

TaskPing SHALL recover from expired authorization for completion and undo writes without asking the user to reauthorize when a single refresh is sufficient.

#### Scenario: Expired access token during writeback

- **WHEN** Google rejects a completion or undo write with an authorization error
- **THEN** TaskPing refreshes the access token and retries the write once
- **AND** if the retry still fails, keeps the remote task state unchanged and offers a sign-in action

### Requirement: Protect task operations from duplicate side effects

TaskPing SHALL ensure a single user action produces at most one remote state change per task.

#### Scenario: Concurrent complete and undo

- **WHEN** an undo is requested while the completion write for the same task is still in progress
- **THEN** TaskPing does not send two conflicting writes for that task
- **AND** the task's visible state matches the last confirmed write
