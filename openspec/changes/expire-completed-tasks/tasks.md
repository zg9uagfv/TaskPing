# Tasks

## 1. Completion retention

- [x] 1.1 Prepare and run regression checks for same-day retention, next-day expiration, overdue completions, and in-flight undo before implementation. Freeze the tests after human review.
- [x] 1.2 Add timestamped local completion records and implement expiry and undo eligibility. Verify the frozen state tests pass.
- [x] 1.3 Integrate cleanup with the lifecycle loop, menu appearance, and task details. Verify expired rows disappear without a successful refresh while today's completed rows remain.

## 2. Verification

- [x] 2.1 Run SwiftPM tests, Xcode build, and menu lifecycle checks against the candidate.
- [x] 2.2 Obtain independent agy code review and record findings and final verification results.
