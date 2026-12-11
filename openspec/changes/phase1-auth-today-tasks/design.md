# Design

## Context

The repository now contains product and agent workflow documents plus a native macOS menu bar application (`TaskPing.xcodeproj` and `Package.swift`). The application is constrained to native Swift, SwiftUI, and AppKit; it uses CryptoKit and Keychain Services alongside system Darwin sockets.

Google's installed-app OAuth client is a public client, but its token endpoint still requires the `client_secret` from the downloaded client JSON. TaskPing keeps that value in a gitignored local resource (`TaskPing/GoogleOAuthClientSecret.txt`) and ships only an example placeholder, so it is neither embedded in tracked source nor exposed in `Info.plist`; end users never supply a secret. Google Tasks due values retain date precision only, so TaskPing compares the date component directly.

## Goals / Non-Goals

**Goals:**
- Complete browser based OAuth with a loopback callback and PKCE.
- Keep refresh credentials in Keychain and recover expired access tokens.
- Display today's incomplete tasks from the menu bar.
- Distinguish signed out, loading, loaded, empty, stale, and reauthentication-required states.

**Non-Goals:**
- Reminder scheduling, flashing icons, notifications, and acknowledgment state machine.
- Completing tasks and writing status back to Google.
- Offline mutation queue and sleep/wake reminder recovery.
- Multiple account support.

## Decisions

- Use the system browser and a temporary listener bound to 127.0.0.1. Generate a cryptographically secure state and PKCE verifier for each authorization attempt.
- Implement the callback with Darwin BSD sockets (`socket`/`bind`/`listen`/`accept`) and use CryptoKit for the S256 challenge. `NWListener` failed with POSIX EINVAL for every configuration on the target macOS 27.2.1 build, while BSD loopback sockets worked.
- Store refresh credentials in Keychain. Keep access tokens in memory and refresh them on demand; include the installed client's secret in both token requests.
- Use the Google Tasks REST API directly through URLSession. Do not add an SDK.
- Define today using the Mac's current calendar and time zone. Compare the Google due date's calendar components without converting its timestamp to local time.
- Present authentication and task loading states in the menu bar UI. A failed refresh remains distinguishable from a successfully loaded empty list.
- Configure App Sandbox for outgoing network access and loopback callback listening. The signed Xcode target was verified to bind the loopback socket, exchange tokens, and fetch tasks through the system proxy.

## Risks / Trade-offs

- OAuth desktop client configuration and consent screen publication are developer setup tasks. The repository intentionally excludes the installed client's secret, so a fresh checkout needs a local copy of `GoogleOAuthClientSecret.txt` before sign-in works.
- Google may omit a refresh token on later authorization responses. Existing valid Keychain credentials must remain intact.
- Loopback callback behavior under App Sandbox was verified in the signed target using BSD sockets; Network.framework's `NWListener` is avoided because it fails with EINVAL here.
- Xcode 27.2, Swift 6, the macOS 14 deployment target, and the build commands are recorded in [初始化](../../../docs/agents/setup.md).
