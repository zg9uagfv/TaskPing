# Tasks

## 1. Native application foundation

- [x] 1.1 Create the native macOS menu bar application target using SwiftUI and AppKit.
- [x] 1.2 Set the macOS deployment target (14.0) and record the Xcode (27.2) and Swift (6.4.2) versions in `docs/agents/setup.md`.
- [x] 1.3 Enable App Sandbox and the network entitlements needed for Google API access and the loopback callback.

## 2. Google account authorization

- [x] 2.1 Configure the Google Cloud project, Tasks API, consent screen, and desktop OAuth client.
- [x] 2.2 Implement loopback callback authorization with per-attempt state and PKCE S256 using Darwin BSD sockets and CryptoKit.
- [x] 2.3 Store and retrieve refresh credentials with Keychain Services.
- [ ] 2.4 Implement access token refresh, preserving a valid existing refresh token when Google omits a replacement.
- [ ] 2.5 Present sign-in, cancellation, network failure, and reauthentication-required states.

## 3. Today task list

- [x] 3.1 Fetch task lists and tasks using the Google Tasks REST API and the minimum required OAuth scope.
- [x] 3.2 Filter incomplete tasks by the current local calendar date without time zone shifting the Google due date.
- [x] 3.3 Present loading, populated, empty, stale, retry, and signed-out states from the menu bar.
- [ ] 3.4 Verify first login, cancellation, restart session recovery, access token refresh, revoked authorization, and date filtering with an isolated account.

勾选仅表示实现已落地并有运行态证据；2.4、2.5、3.4 仍待阶段 1 的隔离账号验证与第 2/3 道门禁。证据与门禁状态见 [review.md](review.md)。
