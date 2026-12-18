# Design

## Context

`GoogleTasksPage.Item.dueGroup(on:)` determines the current task sections. `TaskReminderSchedule` parses the first valid `HH:mm` tag in the title, then notes. `GoogleTasksWriteback` currently sends task status updates and `GoogleOAuthClient` owns confirmed mutations and list refreshes.

## Decisions

- Extend every incomplete task row (`Open` and `Overdue`, excluding `Completed`) with a date and time editing action. Prepopulate the current due date and effective tagged time. Allow date-only changes, and leave completion available through the existing checkbox.
- Extract the current time-tag matching grammar into a shared parser that also identifies the matched text range. Replace only the effective valid tag in its original field. Append to the title if the user sets a time on an untagged task. Date-only changes omit the title and notes from the write.
- Represent the selected local date and optional new reminder time as a typed reschedule request. Format the selected date for the `due` field without shifting the calendar date through UTC conversion. Send a single partial PATCH with the changed fields and apply the confirmed response to the task identified by list ID and task ID.
- Reuse the existing retry and mutation coordination. Prevent duplicate or overlapping writes for the same task, and prevent a stale refresh from restoring the pre-edit task. Distinguish status failures from reschedule failures so exiting the editor after a failed reschedule offers retry on the reschedule button rather than the completion checkbox. Preserve unrelated task content and status. Report rejected saves and retain the original visible task until confirmation.
- Reuse `dueGroup(on:)` for the resulting section and the shared tag parser for reminders. A reschedule to today places or keeps the task in `Open` and uses the updated reminder time; a reschedule to a past date moves it to `Overdue`; a reschedule to a date beyond today removes the task from the visible day lists. Use both existing interface languages for editing, failure, and save feedback.

## Boundaries

The Google Tasks API supports a scheduled date without a readable or writable time component and a partial task update. See [Task resource](https://developers.google.com/workspace/tasks/reference/rest/v1/tasks) and [tasks.patch](https://developers.google.com/workspace/tasks/reference/rest/v1/tasks/patch). Time is therefore represented by the existing TaskPing label convention. Independent isolated-account verification is required for the remote data mutation.

## Risks

- An older title or notes snapshot can overwrite newer external edits. Use the latest known task, avoid unrelated writes, and reconcile stale refreshes with confirmed mutations.
- Google may restrict edits on assigned tasks or reject authorization. Display the confirmed current state and a retry or reauthorization path when applicable.
