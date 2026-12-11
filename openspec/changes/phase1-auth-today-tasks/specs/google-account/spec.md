# Spec Delta

## Purpose

This capability lets a TaskPing user authorize access to Google Tasks through the system browser and keep the session usable across application launches.

## ADDED Requirements

### Requirement: Native account authorization
TaskPing SHALL let a user authorize Google Tasks access from the macOS menu bar application without asking the user to create a Google Cloud project or provide an OAuth client secret.

#### Scenario: User completes first authorization
- **WHEN** the user starts login and grants the requested Google Tasks permission in the system browser
- **THEN** TaskPing exchanges the authorization code using PKCE and establishes an account session
- **AND** the application uses a loopback callback bound to 127.0.0.1

#### Scenario: User cancels authorization
- **WHEN** the user cancels consent or closes the browser before completing authorization
- **THEN** TaskPing ends the login attempt, closes its callback listener, and remains logged out

#### Scenario: Callback state does not match
- **WHEN** the callback state differs from the state generated for the current login attempt
- **THEN** TaskPing rejects the callback and does not establish a session

### Requirement: Protect OAuth credentials
TaskPing SHALL protect OAuth credentials and avoid exposing them in application logs.

#### Scenario: Store refresh credential
- **WHEN** Google returns a refresh token
- **THEN** TaskPing stores it in the macOS Keychain
- **AND** does not store it in preferences or log output

#### Scenario: Refresh an expired access token
- **WHEN** a valid session needs an access token and its current token has expired
- **THEN** TaskPing refreshes the access token without asking the user to authorize again
- **AND** preserves a still-valid refresh token when the response omits a replacement

#### Scenario: Authorization is revoked
- **WHEN** Google rejects refresh because authorization is invalid or revoked
- **THEN** TaskPing marks the session as requiring login and presents a login action
- **AND** does not repeatedly retry the invalid credential

#### Scenario: Network is unavailable during refresh
- **WHEN** refresh cannot complete because the network is unavailable
- **THEN** TaskPing retains the stored session and reports that account data cannot currently be refreshed

### Requirement: Isolate login callback
TaskPing SHALL use a short-lived loopback listener for each authorization attempt.

#### Scenario: Complete or abandon login
- **WHEN** login succeeds, fails, is cancelled, or times out
- **THEN** TaskPing closes the listener and invalidates the attempt's state and PKCE verifier
