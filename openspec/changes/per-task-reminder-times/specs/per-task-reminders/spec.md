## ADDED Requirements

### Requirement: Deliver reminders when incomplete tasks reach their scheduled time

TaskPing SHALL remind the user about each incomplete task with a valid time tag when the task's scheduled local date and time arrives, honoring the selected reminder style.

#### Scenario: Task reaches a tagged time outside the fallback times

- **WHEN** an incomplete task is scheduled for today and has a valid `09:30` time tag
- **THEN** TaskPing delivers its reminder at the first check at or after 09:30 on that date

#### Scenario: Multiple tasks reach their time together

- **WHEN** several incomplete tasks reach their scheduled time on the same check
- **THEN** TaskPing includes every eligible task in the reminder delivery
- **AND** a later refresh does not deliver another initial reminder for the same task and scheduled occurrence within the current account session

#### Scenario: Task is already completed

- **WHEN** an already completed task reaches its scheduled time
- **THEN** TaskPing skips that task

#### Scenario: Choose a time from the title or notes

- **WHEN** a task has a valid standalone 24-hour `HH:mm` tag in its title or notes
- **THEN** TaskPing uses the first valid tag in the title, or the first valid tag in the notes if the title has none
- **AND** a task without a valid tag remains eligible at the existing fallback times

#### Scenario: Observe a task after its tagged time

- **WHEN** a refresh first observes an incomplete task after its tagged time on the same local date
- **THEN** TaskPing includes it in the next reminder check
