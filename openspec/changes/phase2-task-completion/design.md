# Design

## Context

TaskPing already has a native menu bar target, a Tasks REST reader, and an OAuth client that stores refresh tokens in Keychain and refreshes access tokens on demand. `ContentView` presents the fetched list read-only; there is no mutation path. The app is sandboxed with network client and server entitlements, and Google requests go through the system proxy. See `proposal.md` for motivation and `specs/task-completion/spec.md` for the behavior contract.

This change mutates persistent Google Tasks data, so it is treated as a high-boundary change: no release without a reviewer who did not implement it and separate verification evidence.

## Goals / Non-Goals

**Goals:**

- Add a single confirmed PATCH writeback path for `status=completed` and `status=needsAction`.
- Keep the visible task list truthful while a write is in flight or has failed.
- Provide one-shot undo for completions made in the current session.

**Non-Goals:**

- Offline mutation queue, persisted pending actions, or retry after restart.
- Reminder scheduling, notifications, flashing icon, and the acknowledgment state machine.
- Completing tasks that were completed outside TaskPing, or multi-account support.
- Changing how today's tasks are filtered or fetched, except for hiding locally completed tasks until undo or refresh.

## Decisions

- **Writeback lives beside the account client, not in the view.** `GoogleOAuthClient` owns the access token and refresh logic; it exposes complete/undo operations that obtain a token and call a pure `GoogleTasksClient` PATCH helper. Alternative: call PATCH directly from `ContentView` — rejected because it would duplicate token handling and refresh. A separate service object was rejected as a one-caller wrapper.
- **PATCH by list ID and task ID with `{"status": ...}`.** Google Tasks accepts this without a new scope. Alternative: rewriting whole task objects — rejected because it can overwrite fields TaskPing does not manage.
- **Optimistic UI only after confirmation.** The task stays in the list while the request runs, then is removed on success or given a retryable failure state. Alternative: remove immediately and restore on failure — rejected because the spec forbids presenting an unconfirmed change as a remote success.
- **One-shot actions serialized by task key.** An in-flight set under `@MainActor` suppresses repeated complete/undo and conflicting writes for the same task. Alternative: allowing both and last-write-wins — rejected by the duplicate side effect requirement.
- **In-memory undo records.** A dictionary keyed by list ID + task ID records completions made this session, including the task needed to restore the row. It is cleared on restart. Alternative: persisting to UserDefaults — deferred to the offline queue stage.
- **401 triggers one forced refresh and one retry.** The existing token cache prevents routine reauthorization; a forced refresh path is needed because the cached token may be the one Google rejected.
- **Mutation state is a pure type, not scattered booleans in the view.** An in-flight key set, an undo record map, and per-task failure state live in one value that the view renders. Alternative: keeping them as `@State` flags — rejected because the serialized/one-shot rules could not be tested without driving the menu bar. A `TaskPingTests` target drives this model and the PATCH request builder directly; the menu panel itself remains manually verified.

## Risks / Trade-offs

- [A task is completed or reopened outside TaskPing while an undo record exists] → Treat Google as authoritative on refresh; drop the undo record if the PATCH returns not found or the refreshed task is already completed.
- [Writeback fails because the network or proxy is unavailable] → Keep the task and remote state unchanged, show a retry action, and never mark success locally.
- [Concurrent complete and undo for one task] → Serialize by task key and show the last confirmed state; no two writes are sent.
- [Persistent data is modified] → Require an independent reviewer plus isolated-account verification before release; record both in `review.md`.
- [Undo is unavailable after restart] → Accepted for this change; users can reopen the task in Google Tasks. Documented in the capability spec.

## Migration Plan

No persisted schema, Keychain format, or published API changes; no migration is needed. Rollback is a code revert: no Google-side state is created by this change beyond the user's explicit complete/undo actions.

## Open Questions

None. Undo scope is fixed to the current session by the approved contract; offline queue and reminder semantics belong to later stages.
