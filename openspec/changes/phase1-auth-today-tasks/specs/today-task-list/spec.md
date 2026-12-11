# Spec Delta

## Purpose

This capability presents a signed-in user's tasks due today in the TaskPing menu bar application.

## ADDED Requirements

### Requirement: Show today's incomplete tasks
TaskPing SHALL show the signed-in user's tasks whose Google Tasks due date is today and whose status is incomplete.

#### Scenario: Filter tasks by due date and status
- **WHEN** TaskPing loads tasks for the current local calendar date
- **THEN** it includes tasks with a due date matching that calendar date and status needsAction
- **AND** excludes tasks due on another date and tasks with status completed

#### Scenario: Compare Google due dates
- **WHEN** TaskPing compares a Google Tasks due value with today's date
- **THEN** it compares the due value's calendar date without shifting it through the Mac's time zone

#### Scenario: No tasks are due today
- **WHEN** the account has no incomplete tasks due today
- **THEN** the menu bar task list shows an empty state

### Requirement: Refresh the task list
TaskPing SHALL load the task list after successful login and provide a way to refresh it while signed in.

#### Scenario: Load after login
- **WHEN** TaskPing establishes an authorized session
- **THEN** it requests the task list and displays the tasks due today

#### Scenario: Refresh while offline
- **WHEN** a refresh fails because the network is unavailable
- **THEN** TaskPing indicates that the list may be stale and offers retry
- **AND** does not present an empty list as a successful refresh

#### Scenario: API authorization expires
- **WHEN** the Tasks API reports that the access token is expired
- **THEN** TaskPing refreshes the token and retries the task request once

### Requirement: Identify account state
TaskPing SHALL show whether the user needs to sign in or can view task data.

#### Scenario: Signed out
- **WHEN** no valid session exists
- **THEN** the menu bar menu provides a sign-in action

#### Scenario: Signed in
- **WHEN** a valid session exists
- **THEN** the menu bar menu provides today's task list and account access
