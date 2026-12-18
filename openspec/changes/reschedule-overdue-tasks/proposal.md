# Reschedule incomplete tasks

## Why

Both today's (`Open`) and overdue (`Overdue`) incomplete tasks may need a new due date or reminder time. TaskPing should let the user reschedule any visible incomplete task or complete it directly from the menu, while keeping `Completed` rows limited to undo.

## What Changes

- Offer a date and reminder time editor for every incomplete task in `Open` (today) and `Overdue`; do not offer rescheduling on `Completed` rows.
- Save the new due date to Google Tasks and the chosen reminder time as an `HH:mm` tag in the task's title or notes. Update the task's section (`Open`, `Overdue`, or hidden future) and local reminder schedule after Google confirms the change.
- Keep the completion action available on both `Open` and `Overdue` rows. A confirmed completion moves the task into `Completed` and follows the daily retention rule in `expire-completed-tasks`.

## Capabilities

### New Capabilities

- `overdue-task-rescheduling` defines editing and saving the due date and reminder time of any visible incomplete task (`Open` and `Overdue`).

### Modified Capabilities

None in the accepted main specifications. The active `show-overdue-tasks` and `per-task-reminder-times` changes establish the display and reminder behavior this change extends.

## Impact

The change affects incomplete task rows (`Open` and `Overdue`), editing, remote task writeback, reminders, and localization. It depends on the existing overdue and task completion behaviors.
