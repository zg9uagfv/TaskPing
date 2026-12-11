# Review Record

## Gate 1: Specification Review

- Decision: Approved, based on the user's confirmation in this conversation that they reviewed the change.
- Reviewer identity: User; name not provided.
- Date: 2026-12-11 (workspace date).
- Scope: `proposal.md`, `design.md`, `tasks.md`, `specs/google-account/spec.md`, and `specs/today-task-list/spec.md`.
- Reviewed candidate: workspace contents with SHA-256 digests below; no commit was present for this candidate.
  - `proposal.md`: `a19899b9207d72ae514c45a1d2b128b1eae2107972bf6a9fb240fccef543b9f7`
  - `design.md`: `ccf10b922b9ffa7817f6cc3144f1a8f48d0efa10064352ee0e550d4ef6c6ea21`
  - `tasks.md`: `dace22050883b377f81f00dd639d8ad206cc093c4f2b13b6c0d396831a32c6bb`
  - `specs/google-account/spec.md`: `3c75bdd8fce944581d8130b834ceb0789d8a1ef9287c449a5dd83121bd875cde`
  - `specs/today-task-list/spec.md`: `6ff9d441b97a7d12c7985bae3dc54478acf0f9f58bc518140f3fffa08956e827`
- Evidence: user message “我已经审过了。” in the conversation on 2026-12-11.
- Limit: approval evidence is the user's statement; no separate identity or external approval system was verified.

## Gate 2: Test Review

- Status: Pending. No tests or test baseline have been prepared or reviewed.

## Gate 3: Final Review

- Status: Pending.

## Post-Gate 1 Documentation Update

- Date: 2026-12-11.
- Reason: implementation and run-state evidence made several approved documents stale (no Xcode project, Network-based callback, no client secret in token requests). This update is documentation only; the `specs/` deltas were not changed.
- Scope and new digests:
  - `AGENTS.md`: `f1d9369a7fc55a8acd0dabcc19537962eb35f385bfa1f015796687a7baaddd52`
  - `docs/agents/setup.md`: `00bc35f8acc69ec1aead74cc73473e14801abfdd89262ec38c46d92dc26bba37`
  - `docs/taskping-mvp.md`: `2ede2c15d88be963243c057bf89d277cf6b4a96e755403567d8e6a061349b379`
  - `design.md`: `7aa73fb4ee53486e21234ee26cc88955ced21d227b84e59b77749d25a9ec2ab9`
  - `tasks.md`: `159bbc707275cf8fbfd11d89fc6124724753e26a9f8566fae997cce198eb71d3`
- Limit: the Gate 1 approval above refers to the earlier digests. `design.md` and `tasks.md` now describe a different callback transport and secret handling; if strict gating applies, re-confirmation is required before archiving.
- Run-state evidence, not a substitute for Gate 2/3: `swift build` and `xcodebuild ... build` exited 0. Browser authorization completed, a refresh token was stored in Keychain (`com.taskping.google / refresh-token`), and a direct check confirmed refresh (expires_in 3599) plus 7 task lists with 2 tasks due today.
- Not verified: isolated test account, cancellation, revoked authorization, restart session recovery, automated tests, or scripted verification. Gates 2 and 3 remain pending.
- Git: commit `2ea005d` was pushed to `main` with explicit user authorization over the SSH remote. The secret resource is gitignored; only `GoogleOAuthClientSecret.example.txt` is tracked. GitHub secret scanning initially blocked the push because the secret had been placed in `Info.plist`; the value was removed, the commit amended, and the push then succeeded.
