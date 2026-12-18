# Expire completed tasks

## Why

Completed tasks accumulate while TaskPing stays open across days. The menu should show completions relevant to the current day.

## What Changes

- Keep a task in Completed through the local calendar day on which Google confirms its completion.
- Remove the completed row and its undo action when the local date changes, including when the app stays open or wakes from sleep.
- Keep the task completed in Google Tasks when its local row expires.

## Capabilities

### New Capabilities

- `completed-task-retention` covers the lifetime of local completed rows and undo actions.

### Modified Capabilities

None in the accepted main specifications. The active `phase2-task-completion` change provides the completion and undo behavior that this change extends. Reconcile its session-only undo wording when the two changes are synchronized.

## Impact

The change affects the local completion state, menu rows, and the app lifecycle. It requires no new Google Tasks API call, persistence, or dependency.
