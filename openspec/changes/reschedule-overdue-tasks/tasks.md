# Tasks

## 1. Test preparation

- [x] 1.1 Prepare regression tests for date formatting, title-first tag replacement, adding a tag, date-only edits, PATCH payload, errors, and overlapping writes. Establish Red and freeze after review under the user's authorized automatic confirmation workflow.

## 2. Implementation

- [x] 2.1 Add the rescheduling request and shared time-tag parsing and editing logic; verify frozen date and tag tests.
- [x] 2.2 Add confirmed Google Tasks PATCH writeback and per-task mutation coordination; verify request, retry, and failure tests.
- [x] 2.3 Add the native overdue editor and localized labels; verify the menu shows the correct groups and reminder time after confirmed edits.

## 3. Verification

- [x] 3.1 Verify all regression tests, build the macOS app, and exercise native editing, save failure, and successful retry with a mock executor.
- [ ] 3.2 Use an isolated Google account to confirm dates, labels, task completion, and reminders against the real API.
- [x] 3.3 Obtain independent agy review and verify all issues are resolved against the final candidate.

## 4. Expand rescheduling to all incomplete tasks (Open + Overdue)

- [x] 4.1 Revise specs and pass Spec Review Gate ① for extending date & reminder editing to all incomplete tasks (`Open` + `Overdue`), excluding `Completed`.
- [x] 4.2 Add and freeze regression tests covering today-task rescheduling (same-day time update, moving to future/past, reschedule vs status failure kind) and pass Test Review Gate ②.
- [x] 4.3 Enable date & reminder editing on all incomplete task rows (`Open` + `Overdue`) via OpenCode `local-qwen4-35b-a3b/Qwen4-35B-A3B` Coder and verify `swift test` and `xcodebuild`.
- [x] 4.4 Complete independent agy review on the updated candidate.
