import Foundation
import XCTest
@testable import TaskPing

final class OverdueReschedulingTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: 2026, month: 12, day: day, hour: hour, minute: minute
        ))!
    }

    private func task(title: String?, notes: String? = nil) -> GoogleTasksPage.Item {
        GoogleTasksPage.Item(id: "task-1", title: title, status: "needsAction",
                             due: "2026-12-17T00:00:00.000Z", notes: notes, listID: "list-1")
    }

    private func save(
        _ task: GoogleTasksPage.Item,
        date: Date,
        reminderMinute: Int?,
        confirmed: [String: String]
    ) async throws -> (body: [String: String], result: GoogleTasksPage.Item) {
        var requests: [URLRequest] = []
        let result = try await GoogleTasksWriteback.reschedule(
            task: task,
            to: TaskRescheduleRequest(dueDate: date, reminderMinute: reminderMinute),
            accessToken: "test-token", calendar: calendar
        ) { request in
            requests.append(request)
            return (try JSONSerialization.data(withJSONObject: confirmed),
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        XCTAssertEqual(requests.count, 1, "Saving must send one PATCH request")
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.url?.path, "/tasks/v1/lists/list-1/tasks/task-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        let body = try XCTUnwrap(request.httpBody)
        return (try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String]), result)
    }

    func testRescheduleToTodayReplacesEffectiveTitleTagAndPreservesOtherText() async throws {
        let task = task(title: "交报告 09:00 and 17:00", notes: "Review 10:00")
        let (body, result) = try await save(task, date: date(18, 0, 30), reminderMinute: 14 * 60 + 30,
                                           confirmed: ["id": "task-1", "status": "needsAction",
                                                       "title": "交报告 14:30 and 17:00", "notes": "Review 10:00",
                                                       "due": "2026-12-18T00:00:00.000Z"])

        XCTAssertEqual(body, ["due": "2026-12-18T00:00:00.000Z", "title": "交报告 14:30 and 17:00"])
        XCTAssertEqual(result.key, task.key)
        XCTAssertEqual(result.notes, "Review 10:00")
        XCTAssertEqual(result.dueGroup(on: calendar.dateComponents([.year, .month, .day], from: date(18))), .today)
        var schedule = TaskReminderSchedule()
        XCTAssertTrue(schedule.dueTasks([result], at: date(18, 14, 29), includeFallback: false, calendar: calendar).tagged.isEmpty)
        XCTAssertEqual(schedule.dueTasks([result], at: date(18, 14, 30), includeFallback: false, calendar: calendar).tagged.map(\.key), [task.key])
    }

    func testRescheduleToFutureReplacesEffectiveNotesTagAndPreservesTitle() async throws {
        let task = task(title: "交报告 25:00", notes: "Review 09:00\nKeep 17:00")
        let (body, result) = try await save(task, date: date(19), reminderMinute: 8 * 60 + 5,
                                           confirmed: ["id": "task-1", "status": "needsAction", "title": "交报告 25:00",
                                                       "notes": "Review 08:05\nKeep 17:00", "due": "2026-12-19T00:00:00.000Z"])

        XCTAssertEqual(body, ["due": "2026-12-19T00:00:00.000Z", "notes": "Review 08:05\nKeep 17:00"])
        XCTAssertEqual(result.title, task.title)
        XCTAssertNil(result.dueGroup(on: calendar.dateComponents([.year, .month, .day], from: date(18))))
        var schedule = TaskReminderSchedule()
        XCTAssertTrue(schedule.dueTasks([result], at: date(18, 23, 59), includeFallback: true, calendar: calendar).tagged.isEmpty)
        XCTAssertEqual(schedule.dueTasks([result], at: date(19, 8, 5), includeFallback: false, calendar: calendar).tagged.map(\.key), [task.key])
    }

    func testSelectedTimeAppendsTagToUntaggedTitle() async throws {
        let task = task(title: "交报告", notes: "Keep notes")
        let (body, result) = try await save(task, date: date(19), reminderMinute: 9 * 60,
                                           confirmed: ["id": "task-1", "status": "needsAction", "title": "交报告 09:00",
                                                       "notes": "Keep notes", "due": "2026-12-19T00:00:00.000Z"])

        XCTAssertEqual(body, ["due": "2026-12-19T00:00:00.000Z", "title": "交报告 09:00"])
        XCTAssertEqual(result.notes, task.notes)
    }

    func testDateOnlyEditOmitsTitleNotesAndStatusFromPatch() async throws {
        let task = task(title: "交报告 09:00", notes: "Keep notes")
        let (body, result) = try await save(task, date: date(20), reminderMinute: nil,
                                           confirmed: ["id": "task-1", "status": "needsAction", "title": "交报告 09:00",
                                                       "notes": "Keep notes", "due": "2026-12-20T00:00:00.000Z"])

        XCTAssertEqual(body, ["due": "2026-12-20T00:00:00.000Z"])
        XCTAssertEqual(result.title, task.title)
        XCTAssertEqual(result.notes, task.notes)
        XCTAssertEqual(result.status, "needsAction")
    }

    func testRejectedSaveReportsErrorWithoutConfirmedTask() async throws {
        let task = task(title: "交报告 09:00")
        var attempts = 0
        do {
            _ = try await GoogleTasksWriteback.reschedule(
                task: task, to: TaskRescheduleRequest(dueDate: date(19), reminderMinute: 600),
                accessToken: "test-token", calendar: calendar
            ) { request in
                attempts += 1
                return (Data(), HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!)
            }
            XCTFail("A rejected PATCH must not return a confirmed task")
        } catch {
            XCTAssertEqual(error as? GoogleTasksWritebackError, .requestFailed(503))
        }
        XCTAssertEqual(attempts, 1)
    }

    func testRescheduleAndCompletionCannotOverlapButDifferentTasksCan() {
        var state = TaskMutationState()
        let key = task(title: "交报告").key
        let otherKey = GoogleTaskKey(listID: "list-2", taskID: key.taskID)

        XCTAssertTrue(state.beginReschedule(for: key))
        XCTAssertTrue(state.isInFlight(key))
        XCTAssertFalse(state.beginReschedule(for: key))
        XCTAssertFalse(state.beginCompletion(for: key))
        XCTAssertTrue(state.beginCompletion(for: otherKey))
        XCTAssertFalse(state.beginReschedule(for: otherKey))
        state.rescheduleSucceeded(key)
        XCTAssertFalse(state.isInFlight(key))
        XCTAssertTrue(state.beginCompletion(for: key))
    }

    func testRescheduleFailureReleasesMutationForRetry() {
        var state = TaskMutationState()
        let key = task(title: "交报告").key

        XCTAssertTrue(state.beginReschedule(for: key))
        state.rescheduleFailed(key)
        XCTAssertFalse(state.isInFlight(key))
        XCTAssertTrue(state.isFailed(key))
        XCTAssertTrue(state.beginReschedule(for: key))
    }

    private func todayTask(
        id: String = "task-1",
        title: String?,
        notes: String? = nil,
        listID: String = "list-1"
    ) -> GoogleTasksPage.Item {
        GoogleTasksPage.Item(
            id: id, title: title, status: "needsAction",
            due: "2026-12-18T00:00:00.000Z", notes: notes, listID: listID
        )
    }

    func testTaskListSectionsOfferReschedulingForOpenAndOverdueOnly() {
        let today = calendar.dateComponents([.year, .month, .day], from: date(18))
        let openItem = todayTask(id: "open-1", title: "Today task 09:00")
        let overdueItem = GoogleTasksPage.Item(
            id: "overdue-1", title: "Overdue task", status: "needsAction",
            due: "2026-12-17T00:00:00.000Z", listID: "list-1"
        )
        let completedItem = todayTask(id: "done-1", title: "Done task")

        let sections = ContentView.taskListSections(
            tasks: [openItem, overdueItem],
            undoableTasks: [completedItem],
            on: today,
            language: .english
        )

        XCTAssertEqual(sections.map(\.kind), [.open, .overdue, .completed])
        XCTAssertEqual(sections.first { $0.kind == .open }?.tasks.map(\.key), [openItem.key])
        XCTAssertEqual(sections.first { $0.kind == .overdue }?.tasks.map(\.key), [overdueItem.key])
        XCTAssertEqual(sections.first { $0.kind == .completed }?.tasks.map(\.key), [completedItem.key])
        XCTAssertEqual(sections.first { $0.kind == .open }?.allowsRescheduling, true)
        XCTAssertEqual(sections.first { $0.kind == .overdue }?.allowsRescheduling, true)
        XCTAssertEqual(sections.first { $0.kind == .completed }?.allowsRescheduling, false)
    }

    func testRescheduleTodayTaskSameDayUpdatesReminderTimeAndStaysOpen() async throws {
        let task = todayTask(title: "站会 09:00", notes: "Daily sync")
        let today = calendar.dateComponents([.year, .month, .day], from: date(18))
        var schedule = TaskReminderSchedule()
        XCTAssertEqual(
            schedule.dueTasks([task], at: date(18, 9, 0), includeFallback: false, calendar: calendar).tagged.map(\.key),
            [task.key]
        )

        let (body, result) = try await save(
            task, date: date(18, 10, 0), reminderMinute: 15 * 60 + 30,
            confirmed: [
                "id": "task-1", "status": "needsAction",
                "title": "站会 15:30", "notes": "Daily sync",
                "due": "2026-12-18T00:00:00.000Z"
            ]
        )

        XCTAssertEqual(body, ["due": "2026-12-18T00:00:00.000Z", "title": "站会 15:30"])
        XCTAssertEqual(result.dueGroup(on: today), .today)
        XCTAssertTrue(schedule.dueTasks([result], at: date(18, 15, 29), includeFallback: false, calendar: calendar).tagged.isEmpty)
        XCTAssertEqual(
            schedule.dueTasks([result], at: date(18, 15, 30), includeFallback: false, calendar: calendar).tagged.map(\.key),
            [task.key]
        )
    }

    func testRescheduleTodayTaskToFutureRemovesFromTodayAndSchedulesOnFutureDate() async throws {
        let task = todayTask(title: "周报 11:00")
        let today = calendar.dateComponents([.year, .month, .day], from: date(18))

        let (body, result) = try await save(
            task, date: date(20), reminderMinute: 10 * 60 + 15,
            confirmed: [
                "id": "task-1", "status": "needsAction",
                "title": "周报 10:15", "due": "2026-12-20T00:00:00.000Z"
            ]
        )

        XCTAssertEqual(body, ["due": "2026-12-20T00:00:00.000Z", "title": "周报 10:15"])
        XCTAssertEqual(result.status, "needsAction")
        XCTAssertNil(result.dueGroup(on: today))
        var schedule = TaskReminderSchedule()
        let todayDue = schedule.dueTasks([result], at: date(18, 20, 0), includeFallback: true, calendar: calendar)
        XCTAssertTrue(todayDue.tagged.isEmpty)
        XCTAssertTrue(todayDue.fallback.isEmpty)
        XCTAssertEqual(
            schedule.dueTasks([result], at: date(20, 10, 15), includeFallback: false, calendar: calendar).tagged.map(\.key),
            [task.key]
        )
    }

    func testRescheduleTodayTaskToPastMovesToOverdueAndExcludesFromTodayReminders() async throws {
        let task = todayTask(title: "复盘 14:30", notes: "Keep notes")
        let today = calendar.dateComponents([.year, .month, .day], from: date(18))

        let (body, result) = try await save(
            task, date: date(17), reminderMinute: nil,
            confirmed: [
                "id": "task-1", "status": "needsAction",
                "title": "复盘 14:30", "notes": "Keep notes",
                "due": "2026-12-17T00:00:00.000Z"
            ]
        )

        XCTAssertEqual(body, ["due": "2026-12-17T00:00:00.000Z"])
        XCTAssertEqual(result.dueGroup(on: today), .overdue)
        var schedule = TaskReminderSchedule()
        let todayDue = schedule.dueTasks([result], at: date(18, 14, 30), includeFallback: true, calendar: calendar)
        XCTAssertTrue(todayDue.tagged.isEmpty)
        XCTAssertTrue(todayDue.fallback.isEmpty)
    }

    func testFailureKindDistinguishesRescheduleFromStatusMutations() {
        var state = TaskMutationState()
        let item = todayTask(title: "交报告")
        let key = item.key

        XCTAssertTrue(state.beginReschedule(for: key))
        state.rescheduleFailed(key)
        XCTAssertTrue(state.isFailed(key))
        XCTAssertEqual(state.failureKind(key), .reschedule)

        XCTAssertTrue(state.beginCompletion(for: key))
        XCTAssertNil(state.failureKind(key))
        state.completionFailed(key)
        XCTAssertTrue(state.isFailed(key))
        XCTAssertEqual(state.failureKind(key), .status)

        XCTAssertTrue(state.beginCompletion(for: key))
        state.completionSucceeded(item, at: date(18, 10, 0))
        XCTAssertNil(state.failureKind(key))
        XCTAssertTrue(state.beginUndo(for: key, at: date(18, 10, 5), calendar: calendar))
        state.undoFailed(key)
        XCTAssertTrue(state.isFailed(key))
        XCTAssertEqual(state.failureKind(key), .status)
    }

    func testUnchangedReminderTagOmitsTitleAndNotesFromPatch() async throws {
        let task = todayTask(title: "站会 09:00", notes: "Keep notes")
        let (body, result) = try await save(
            task, date: date(19), reminderMinute: 9 * 60,
            confirmed: [
                "id": "task-1", "status": "needsAction",
                "title": "站会 09:00", "notes": "Keep notes",
                "due": "2026-12-19T00:00:00.000Z"
            ]
        )

        XCTAssertEqual(body, ["due": "2026-12-19T00:00:00.000Z"])
        XCTAssertEqual(result.title, task.title)
        XCTAssertEqual(result.notes, task.notes)
    }

    func testAddingTagToUntaggedTodayTaskAfterFallbackSchedulesTaggedReminderAndSkipsEveningFallback() async throws {
        let untagged = todayTask(title: "报销单")
        var schedule = TaskReminderSchedule()
        let morning = schedule.dueTasks([untagged], at: date(18, 9, 0), includeFallback: true, calendar: calendar)
        XCTAssertEqual(morning.fallback.map(\.key), [untagged.key])

        let (_, tagged) = try await save(
            untagged, date: date(18, 10, 0), reminderMinute: 14 * 60 + 30,
            confirmed: [
                "id": "task-1", "status": "needsAction",
                "title": "报销单 14:30", "due": "2026-12-18T00:00:00.000Z"
            ]
        )

        let atTag = schedule.dueTasks([tagged], at: date(18, 14, 30), includeFallback: false, calendar: calendar)
        XCTAssertEqual(atTag.tagged.map(\.key), [untagged.key])
        let evening = schedule.dueTasks([tagged], at: date(18, 20, 0), includeFallback: true, calendar: calendar)
        XCTAssertTrue(evening.tagged.isEmpty)
        XCTAssertTrue(evening.fallback.isEmpty)
    }

    @MainActor
    func testAuthorizationDeniedDuringRescheduleOrStatusWriteExposesSignIn() {
        let item = todayTask(title: "交报告 09:00")

        let rescheduleClient = GoogleOAuthClient(testingSignedIn: true, tasks: [item])
        rescheduleClient.handleRescheduleError(GoogleOAuthError.authorizationDenied, for: item.key)
        XCTAssertFalse(rescheduleClient.isSignedIn)
        XCTAssertFalse(rescheduleClient.hasStoredSession)
        XCTAssertEqual(rescheduleClient.mutation.failureKind(item.key), .reschedule)
        XCTAssertEqual(rescheduleClient.status.text(in: .english), "Authorization expired. Sign in again.")

        let statusClient = GoogleOAuthClient(testingSignedIn: true, tasks: [item])
        statusClient.handleStatusWriteError(GoogleOAuthError.authorizationDenied, for: item.key, status: .completed)
        XCTAssertFalse(statusClient.isSignedIn)
        XCTAssertFalse(statusClient.hasStoredSession)
        XCTAssertEqual(statusClient.mutation.failureKind(item.key), .status)
        XCTAssertEqual(statusClient.status.text(in: .english), "Authorization expired. Sign in again.")
    }
}
