# Design

## Context

`TaskMutationState.undoRecords` currently stores the original task by list ID and task ID for the entire app session. `GoogleOAuthClient.undoableTasks`, the selected task detail, row toggles, and the reminder scheduler consume this state. `TaskPingLifecycle` already has a 30-second loop independent of network refresh success.

## Decisions

- Add a confirmation timestamp to each undo record in `TaskMutationState`. Keep the original task and timestamp together under the existing task key. Accept an injectable current time and calendar in date-sensitive state operations for tests.
- Use the current local calendar day to determine eligibility. Prune expired records through the lifecycle loop and when the menu appears. Check eligibility before starting undo so a delayed UI update cannot trigger an expired action.
- Keep enough state for an in-flight undo to settle exactly once across midnight. Expiration must not start, cancel, or duplicate a Google write. A stale selection of an expired completed task should return to the task list.
- Prefer the existing lifecycle and account state owner over a separate timer or a UI-only timestamp filter. The first keeps the list, details, undo action, and reminders consistent. The second would only hide rows while leaving expired undo records active.

## Verification boundaries

Use an injected date to verify same-day retention, the calendar boundary, overdue-task completion, and in-flight undo across midnight. Exercise the menu lifecycle without a successful network refresh. No persistence migration is required because existing undo records are session-local.
