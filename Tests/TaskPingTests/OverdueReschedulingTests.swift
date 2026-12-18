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
}
