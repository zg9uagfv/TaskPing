# Proposal

## Why

TaskPing can list today's Google Tasks but offers no way to act on them. The MVP defines completing and acknowledging tasks in later stages; without a completion action the menu bar stays read-only and users must switch to another client. A completion action mutates Google Tasks data, so its observable behavior and failure handling need an agreed contract before code is written.

## What Changes

- Let a signed-in user mark an incomplete task due today as completed from the menu bar, and write that status back to Google Tasks.
- Let the user undo a completion made locally in the current session, writing the task back to `needsAction` so it reappears in today's list.
- Keep a task visible with a retryable error when a write cannot be confirmed; never show an unconfirmed local change as a successful remote update.
- Make repeated complete or undo actions one-shot and idempotent, and retry once after refreshing expired authorization.
- Limit this change to online operation; offline mutation queue, reminder/acknowledgment state machine, notifications, and multiple accounts stay out of scope.

## Capabilities

### New Capabilities

- `task-completion`: Completing and undoing today's tasks from the menu bar, including writeback confirmation, one-shot idempotency, and user-visible recovery behavior.

### Modified Capabilities

None. The existing phase 1 `today-task-list` delta remains active and will be synced separately; this change owns only the new completion behavior.

## Impact

- Adds PATCH support to the Google Tasks client, menu bar controls in the task list, and writeback state in the account client.
- Uses the existing `https://www.googleapis.com/auth/tasks` scope; no third-party SDK, Electron, or WebView.
- Mutates persistent Google Tasks data. Independent review and verification evidence are required before this can be released.
- Undo history lives only in the running app; restarting clears it.
