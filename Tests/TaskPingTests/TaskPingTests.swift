import Foundation
import XCTest
@testable import TaskPing

final class PageSizeInputTests: XCTestCase {
    func testTypingOrPastingAboveTwentyCapsTheValue() {
        XCTAssertEqual(TaskPingPreferences.typedPageSize("15"), 15)
        XCTAssertEqual(TaskPingPreferences.typedPageSize("200"), 20)
        XCTAssertEqual(TaskPingPreferences.typedPageSize(String(repeating: "9", count: 40)), 20)
        XCTAssertNil(TaskPingPreferences.typedPageSize(""))
    }
}

@MainActor
final class ReminderScheduleTests: XCTestCase {
    func testOnlyLocalMorningAndEveningReminderWindowsAreActive() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))

        func date(_ hour: Int, _ minute: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(
                year: 2026, month: 12, day: 11, hour: hour, minute: minute
            )))
        }

        XCTAssertNil(TaskPingReminders.slot(at: try date(8, 59), calendar: calendar))
        XCTAssertEqual(TaskPingReminders.slot(at: try date(9, 0), calendar: calendar), try date(9, 0))
        XCTAssertEqual(TaskPingReminders.slot(at: try date(9, 14), calendar: calendar), try date(9, 0))
        XCTAssertNil(TaskPingReminders.slot(at: try date(9, 15), calendar: calendar))
        XCTAssertEqual(TaskPingReminders.slot(at: try date(20, 0), calendar: calendar), try date(20, 0))
        XCTAssertNil(TaskPingReminders.slot(at: try date(20, 15), calendar: calendar))
    }
}

final class GoogleTasksDecodingTests: XCTestCase {
    func testDecodesTaskWithoutTitleOrListID() throws {
        let lists = try JSONDecoder().decode(
            GoogleTaskListPage.self,
            from: Data(#"{"items":[{"id":"list-1"}]}"#.utf8)
        )
        let tasks = try JSONDecoder().decode(
            GoogleTasksPage.self,
            from: Data(#"{"items":[{"id":"task-1","status":"needsAction","due":"2026-12-11T00:00:00.000Z"}]}"#.utf8)
        )

        XCTAssertEqual(lists.items?.first?.id, "list-1")
        let task = try XCTUnwrap(tasks.items?.first)
        XCTAssertEqual(task.id, "task-1")
        XCTAssertEqual(task.displayTitle, "Untitled task")
        XCTAssertEqual(task.due, "2026-12-11T00:00:00.000Z")
    }
}

final class WritebackRequestTests: XCTestCase {
    func testPatchRequestForCompletion() async throws {
        let key = GoogleTaskKey(listID: "list-1", taskID: "task-1")
        var captured: URLRequest?
        let executor: (URLRequest) async throws -> (Data, URLResponse) = { request in
            captured = request
            return (Data(), Self.response(for: request, status: 200))
        }

        try await GoogleTasksWriteback.setStatus(
            key: key,
            status: .completed,
            accessToken: "test-token",
            request: executor
        )

        let request = try XCTUnwrap(captured)
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.url?.path, "/tasks/v1/lists/list-1/tasks/task-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: String])
        XCTAssertEqual(json["status"], "completed")
    }

    func testPatchRequestForUndo() async throws {
        let key = GoogleTaskKey(listID: "list-2", taskID: "task-2")
        var captured: URLRequest?
        let executor: (URLRequest) async throws -> (Data, URLResponse) = { request in
            captured = request
            return (Data(), Self.response(for: request, status: 200))
        }

        try await GoogleTasksWriteback.setStatus(
            key: key,
            status: .needsAction,
            accessToken: "test-token",
            request: executor
        )

        let request = try XCTUnwrap(captured)
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: String])
        XCTAssertEqual(json["status"], "needsAction")
    }

    private static func response(for request: URLRequest, status: Int) -> HTTPURLResponse {
        HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
    }
}

final class TaskMutationStateTests: XCTestCase {
    private let key = GoogleTaskKey(listID: "list-1", taskID: "task-1")

    func testNewStateHasNoUndo() {
        let state = TaskMutationState()
        XCTAssertFalse(state.canUndo(key))
    }

    func testRepeatedCompletionIsSuppressed() {
        var state = TaskMutationState()
        XCTAssertTrue(state.beginCompletion(for: key))
        XCTAssertFalse(state.beginCompletion(for: key))
    }

    func testSameTaskIDInDifferentListsHasIndependentCompletionState() {
        let otherKey = GoogleTaskKey(listID: "list-2", taskID: key.taskID)
        let task = GoogleTasksPage.Item(id: key.taskID, title: "Report", status: "needsAction", due: nil, listID: key.listID)
        var state = TaskMutationState()

        XCTAssertTrue(state.beginCompletion(for: key))
        XCTAssertTrue(state.beginCompletion(for: otherKey))
        state.completionSucceeded(task)

        XCTAssertTrue(state.canUndo(key))
        XCTAssertFalse(state.canUndo(otherKey))
        XCTAssertFalse(state.isInFlight(key))
        XCTAssertTrue(state.isInFlight(otherKey))
    }

    func testSuccessfulCompletionRecordsUndo() {
        var state = TaskMutationState()
        XCTAssertTrue(state.beginCompletion(for: key))
        let task = GoogleTasksPage.Item(id: key.taskID, title: "Report", status: "needsAction", due: nil, listID: key.listID)
        state.completionSucceeded(task)
        XCTAssertTrue(state.canUndo(key))
        XCTAssertFalse(state.isInFlight(key))
    }

    func testFailedCompletionKeepsTaskRetryable() {
        var state = TaskMutationState()
        XCTAssertTrue(state.beginCompletion(for: key))
        state.completionFailed(key)
        XCTAssertTrue(state.isFailed(key))
        XCTAssertTrue(state.beginCompletion(for: key))
    }

    func testUndoIsOneShot() {
        var state = TaskMutationState()
        let task = GoogleTasksPage.Item(id: key.taskID, title: "Report", status: "needsAction", due: nil, listID: key.listID)
        state.completionSucceeded(task)
        XCTAssertTrue(state.beginUndo(for: key))
        state.undoSucceeded(key)
        XCTAssertFalse(state.canUndo(key))
        XCTAssertFalse(state.beginUndo(for: key))
    }

    func testFailedUndoRemainsRetryable() {
        var state = TaskMutationState()
        let task = GoogleTasksPage.Item(id: key.taskID, title: "Report", status: "needsAction", due: nil, listID: key.listID)
        state.completionSucceeded(task)
        XCTAssertTrue(state.beginUndo(for: key))
        state.undoFailed(key)
        XCTAssertTrue(state.isFailed(key))
        XCTAssertTrue(state.beginUndo(for: key))
    }
}

@MainActor
final class WritebackRetryTests: XCTestCase {
    func testRefreshOnceThenRetrySucceeds() async throws {
        var attempts = 0
        var refreshes = 0
        try await WritebackRetry.perform {
            attempts += 1
            if attempts == 1 { throw GoogleTasksWritebackError.unauthorized }
        } refresh: {
            refreshes += 1
        }
        XCTAssertEqual(attempts, 2)
        XCTAssertEqual(refreshes, 1)
    }

    func testSecondUnauthorizedStopsWithoutMoreRefresh() async throws {
        var attempts = 0
        var refreshes = 0
        do {
            try await WritebackRetry.perform {
                attempts += 1
                throw GoogleTasksWritebackError.unauthorized
            } refresh: {
                refreshes += 1
            }
            XCTFail("Expected unauthorized")
        } catch let error as GoogleTasksWritebackError {
            XCTAssertEqual(error, .unauthorized)
        }
        XCTAssertEqual(attempts, 2)
        XCTAssertEqual(refreshes, 1)
    }
}
