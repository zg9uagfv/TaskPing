# Design

## Context

The repository currently contains product and agent workflow documents but no Xcode project or application source. The application is constrained to native Swift, SwiftUI, and AppKit. OAuth uses Apple's Network and CryptoKit frameworks and Keychain Services.

Google desktop OAuth treats the installed application as a public client. The application must not rely on a client secret embedded in the app. Google Tasks due values retain date precision only, so TaskPing compares the date component directly.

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
- Use Apple's Network and CryptoKit APIs for callback transport and S256 challenge generation.
- Store refresh credentials in Keychain. Keep access tokens in memory and refresh them on demand.
- Use the Google Tasks REST API directly through URLSession. Do not add an SDK.
- Define today using the Mac's current calendar and time zone. Compare the Google due date's calendar components without converting its timestamp to local time.
- Present authentication and task loading states in the menu bar UI. A failed refresh remains distinguishable from a successfully loaded empty list.
- Configure App Sandbox for outgoing network access and loopback callback listening. Verify the precise entitlement behavior with the Xcode target during implementation.

## Risks / Trade-offs

- OAuth desktop client configuration and consent screen publication are developer setup tasks. The app cannot provide credentials that have not been configured.
- Google may omit a refresh token on later authorization responses. Existing valid Keychain credentials must remain intact.
- Loopback listener behavior under App Sandbox must be verified in the real signed application target.
- The repository has no configured Xcode version, deployment target, or build command yet. These must be recorded when the project is created.
