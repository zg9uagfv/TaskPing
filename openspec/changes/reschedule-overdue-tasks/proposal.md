# Reschedule overdue tasks

## Why

An overdue task may need a new date and reminder time. TaskPing should let the user reschedule it or complete it directly from the Overdue section.

## What Changes

- Offer a date and reminder time editor for each overdue task.
- Save the new due date to Google Tasks and the chosen reminder time as an `HH:mm` tag in the task's title or notes. Update the local reminder schedule after Google confirms the change.
- Keep the completion action available. A confirmed completion moves the task into Completed and follows the daily retention rule in `expire-completed-tasks`.

## Capabilities

### New Capabilities

- `overdue-task-rescheduling` defines editing and saving an overdue task's date and reminder time.

### Modified Capabilities

None in the accepted main specifications. The active `show-overdue-tasks` and `per-task-reminder-times` changes establish the display and reminder behavior this change extends.

## Impact

The change affects task rows, editing, remote task writeback, reminders, and localization. It depends on the existing overdue and task completion behaviors.
