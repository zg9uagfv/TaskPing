# Proposal

## Why

TaskPing has no application project yet. The first milestone needs an agreed behavior contract for Google account authorization and the menu bar's today task list before implementation begins.

## What Changes

- Add native Google OAuth authorization using a loopback callback and PKCE.
- Store refresh credentials in Keychain and refresh access tokens without routine user interaction.
- Fetch today's incomplete Google Tasks and present them from the menu bar.
- Define account failure, network failure, task date filtering, and user-visible recovery behavior.

## Capabilities

### New Capabilities
- `google-account`: Native Google OAuth login, secure session storage, token refresh, and authorization recovery.
- `today-task-list`: Show today's incomplete Google Tasks in the macOS menu bar application.

### Modified Capabilities

## Impact

- New native Swift application and Xcode target, using SwiftUI, AppKit, Network, CryptoKit, and Keychain APIs.
- Google Tasks API access using the Tasks OAuth scope.
- App Sandbox network entitlements and user-facing menu bar states.
- No third-party SDK, Electron, or WebView dependency.
