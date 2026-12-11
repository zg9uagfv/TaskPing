# Tasks

## 1. Native application foundation

- [ ] 1.1 Create the native macOS menu bar application target using SwiftUI and AppKit.
- [ ] 1.2 Set the macOS deployment target and record the Xcode and Swift versions.
- [ ] 1.3 Enable App Sandbox and the network entitlements needed for Google API access and the loopback callback.

## 2. Google account authorization

- [ ] 2.1 Configure the Google Cloud project, Tasks API, consent screen, and desktop OAuth client.
- [ ] 2.2 Implement loopback callback authorization with per-attempt state and PKCE S256 using Network and CryptoKit.
- [ ] 2.3 Store and retrieve refresh credentials with Keychain Services.
- [ ] 2.4 Implement access token refresh, preserving a valid existing refresh token when Google omits a replacement.
- [ ] 2.5 Present sign-in, cancellation, network failure, and reauthentication-required states.

## 3. Today task list

- [ ] 3.1 Fetch task lists and tasks using the Google Tasks REST API and the minimum required OAuth scope.
- [ ] 3.2 Filter incomplete tasks by the current local calendar date without time zone shifting the Google due date.
- [ ] 3.3 Present loading, populated, empty, stale, retry, and signed-out states from the menu bar.
- [ ] 3.4 Verify first login, cancellation, restart session recovery, access token refresh, revoked authorization, and date filtering with an isolated account.
