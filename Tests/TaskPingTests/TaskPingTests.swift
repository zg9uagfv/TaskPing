import Foundation
import SwiftUI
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

final class AppVersionTests: XCTestCase {
    func testFormatsMarketingVersionAndBuildNumber() {
        let info: [String: Any] = [
            "CFBundleShortVersionString": "0.2.0",
            "CFBundleVersion": "1"
        ]
        XCTAssertEqual(TaskPingAppVersion.displayString(from: info), "0.2.0 (1)")
    }

    func testFormatsMarketingVersionWithoutBuildNumber() {
        XCTAssertEqual(
            TaskPingAppVersion.displayString(from: ["CFBundleShortVersionString": "0.2.0"]),
            "0.2.0"
        )
        XCTAssertEqual(
            TaskPingAppVersion.displayString(from: [
                "CFBundleShortVersionString": " 0.2.0 ",
                "CFBundleVersion": "   "
            ]),
            "0.2.0"
        )
    }

    func testFallsBackToLocalizedUnknownWhenMetadataMissing() {
        XCTAssertEqual(TaskPingAppVersion.displayString(from: nil, language: .english), "Unknown")
        XCTAssertEqual(TaskPingAppVersion.displayString(from: [:], language: .simplifiedChinese), "未知")
        XCTAssertEqual(
            TaskPingAppVersion.displayString(
                from: ["CFBundleShortVersionString": " ", "CFBundleVersion": "\n"],
                language: .simplifiedChinese
            ),
            "未知"
        )
    }

    func testLocalizesAboutSectionStringsInChinese() {
        let chinese = TaskPingLanguage.simplifiedChinese
        XCTAssertEqual(chinese.text("About"), "关于")
        XCTAssertEqual(chinese.text("Version"), "版本")
        XCTAssertEqual(chinese.text("Unknown"), "未知")
    }

    #if !SWIFT_PACKAGE
    func testAppBundleProvidesConfiguredVersion() {
        XCTAssertEqual(TaskPingAppVersion.displayString(from: Bundle.main.infoDictionary), "0.2.0 (1)")
    }
    #endif
}

final class ThemePreferencesTests: XCTestCase {
    func testThemeRestoresFromUserDefaultsAndFallsBackToSystem() throws {
        let suiteName = "TaskPingThemeTests.\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { store.removePersistentDomain(forName: suiteName) }

        let setting = AppStorage(wrappedValue: TaskPingTheme.system, TaskPingPreferences.themeKey, store: store)
        XCTAssertEqual(setting.wrappedValue, .system)
        setting.wrappedValue = .forest
        XCTAssertEqual(store.string(forKey: TaskPingPreferences.themeKey), TaskPingTheme.forest.rawValue)

        let restored = AppStorage(wrappedValue: TaskPingTheme.system, TaskPingPreferences.themeKey, store: store)
        XCTAssertEqual(restored.wrappedValue, .forest)
        store.set("unknown-theme", forKey: TaskPingPreferences.themeKey)
        XCTAssertEqual(restored.wrappedValue, .system)
    }

    func testOnlyLightAndMidnightOverrideSystemAppearance() {
        XCTAssertEqual(TaskPingTheme.light.preferredColorScheme, .light)
        XCTAssertEqual(TaskPingTheme.midnight.preferredColorScheme, .dark)
        for theme in [TaskPingTheme.system, .forest, .sunset] {
            XCTAssertNil(theme.preferredColorScheme)
            XCTAssertNotEqual(theme.palette(for: .light).accent, theme.palette(for: .dark).accent)
        }
    }
}

final class InterfaceLanguageTests: XCTestCase {
    func testStoresLanguageAndFallsBackToEnglish() throws {
        let suiteName = "TaskPingLanguageTests.\(UUID().uuidString)"
        let store = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { store.removePersistentDomain(forName: suiteName) }

        let setting = AppStorage(wrappedValue: TaskPingLanguage.english, TaskPingLanguage.preferenceKey, store: store)
        XCTAssertEqual(TaskPingLanguage.current(in: store), .english)
        setting.wrappedValue = .simplifiedChinese
        XCTAssertEqual(TaskPingLanguage.current(in: store), .simplifiedChinese)
        let restored = AppStorage(wrappedValue: TaskPingLanguage.english, TaskPingLanguage.preferenceKey, store: store)
        XCTAssertEqual(restored.wrappedValue, .simplifiedChinese)
        setting.wrappedValue = .english
        XCTAssertEqual(restored.wrappedValue, .english)
        store.set("unknown-language", forKey: TaskPingLanguage.preferenceKey)
        XCTAssertEqual(TaskPingLanguage.current(in: store), .english)
    }

    func testChineseResourcesFormatsAndUserText() {
        let chinese = TaskPingLanguage.simplifiedChinese
        XCTAssertEqual(chinese.text("TaskPing Settings"), "TaskPing 设置")
        XCTAssertEqual(chinese.text("Show %lld more tasks", 12), "展开另外 12 项任务")
        XCTAssertEqual(GoogleOAuthError.tokenEndpointRejected(403).text(in: chinese),
                       "Google 令牌服务拒绝了请求（HTTP 403）。请检查 OAuth 客户端和重定向地址配置。")
        XCTAssertEqual(TaskPingStatus.upToDate.text(in: .english), "Tasks are up to date")
        XCTAssertEqual(TaskPingStatus.upToDate.text(in: chinese), "任务已同步")
        let task = GoogleTasksPage.Item(id: "notes", title: "Settings", status: "needsAction", due: nil)
        XCTAssertEqual(task.displayTitle(in: chinese), "Settings")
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

    func testEveryIncompleteTaskIsIncludedAtItsTimeOnlyOnce() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let before = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2026, month: 12, day: 12, hour: 9, minute: 29
        )))
        let due = "2026-12-12T00:00:00.000Z"
        let taggedTitle = GoogleTasksPage.Item(
            id: "same-id", title: "First 09:30", status: "needsAction", due: due,
            notes: "09:00", listID: "inbox"
        )
        let taggedNotes = GoogleTasksPage.Item(
            id: "same-id", title: "Second 24:00", status: "needsAction", due: due,
            notes: "09:30", listID: "work"
        )
        let completed = GoogleTasksPage.Item(id: "completed", title: "Done 09:30", status: "completed", due: due)
        let yesterday = GoogleTasksPage.Item(
            id: "old", title: "Yesterday 09:30", status: "needsAction", due: "2026-12-11T00:00:00.000Z"
        )
        let fallback = GoogleTasksPage.Item(id: "fallback", title: "No time 09:30:01", status: "needsAction", due: due)
        let tasks = [taggedTitle, taggedNotes, completed, yesterday, fallback]
        let atTime = before.addingTimeInterval(60)
        var schedule = TaskReminderSchedule()

        XCTAssertTrue(schedule.dueTasks(tasks, at: before, includeFallback: false, calendar: calendar).tagged.isEmpty)
        let reminders = schedule.dueTasks(tasks, at: atTime, includeFallback: false, calendar: calendar)
        XCTAssertEqual(reminders.tagged.map(\.key), [taggedTitle.key, taggedNotes.key])
        XCTAssertTrue(reminders.fallback.isEmpty)

        let later = atTime.addingTimeInterval(60 * 60)
        let refresh = schedule.dueTasks(tasks, at: later, includeFallback: true, calendar: calendar)
        XCTAssertTrue(refresh.tagged.isEmpty)
        XCTAssertEqual(refresh.fallback.map(\.key), [fallback.key])

        var lateRefresh = TaskReminderSchedule()
        XCTAssertEqual(lateRefresh.dueTasks(tasks, at: later, includeFallback: false, calendar: calendar).tagged.count, 2)
    }
}

final class GoogleTasksDecodingTests: XCTestCase {
    func testGroupsTodayAndOverdueIncompleteTasksByGoogleCalendarDate() throws {
        let page = try JSONDecoder().decode(GoogleTasksPage.self, from: Data(#"""
        {"items":[
          {"id":"today","status":"needsAction","due":"2026-12-12T00:00:00.000Z"},
          {"id":"overdue","status":"needsAction","due":"2026-12-11T00:00:00.000Z"},
          {"id":"future","status":"needsAction","due":"2026-12-13T00:00:00.000Z"},
          {"id":"complete","status":"completed","due":"2026-12-11T00:00:00.000Z"},
          {"id":"undated","status":"needsAction"}
        ]}
        """#.utf8))
        let tasks = try XCTUnwrap(page.items)
        let day = DateComponents(year: 2026, month: 12, day: 12)
        XCTAssertEqual(tasks.filter { $0.dueGroup(on: day) == .today }.map(\.id), ["today"])
        XCTAssertEqual(tasks.filter { $0.dueGroup(on: day) == .overdue }.map(\.id), ["overdue"])
    }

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
        XCTAssertNil(task.notes)
        XCTAssertNil(task.displayNotes)
    }

    func testDecodesNotesForReminderTime() throws {
        let tasks = try JSONDecoder().decode(
            GoogleTasksPage.self,
            from: Data(#"{"items":[{"id":"task-1","status":"needsAction","notes":"Schedule for 09:30"}]}"#.utf8)
        )

        XCTAssertEqual(tasks.items?.first?.notes, "Schedule for 09:30")
    }

    func testDetailsPreserveNotesAndOmitBlankNotes() throws {
        let page = try JSONDecoder().decode(GoogleTasksPage.self, from: Data(#"""
        {"items":[
          {"id":"with-notes","status":"needsAction","notes":"First line\n  Second line"},
          {"id":"blank-notes","status":"needsAction","notes":" \n\t "}
        ]}
        """#.utf8))
        let tasks = try XCTUnwrap(page.items)
        XCTAssertEqual(tasks.first?.displayNotes, "First line\n  Second line")
        XCTAssertNil(tasks.last?.displayNotes)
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

final class CompletedTaskRetentionTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    private func task(_ id: String, due: String = "2026-12-18") -> GoogleTasksPage.Item {
        GoogleTasksPage.Item(id: id, title: id, status: "needsAction", due: due, listID: "list-1")
    }

    func testCompletionRemainsUndoableUntilLocalMidnight() {
        var state = TaskMutationState()
        let task = task("today")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 10, 0))

        let beforeMidnight = date(18, 23, 59, 59)
        state.expireCompletedTasks(at: beforeMidnight, calendar: calendar)

        XCTAssertTrue(state.canUndo(task.key))
        XCTAssertTrue(state.beginUndo(for: task.key, at: beforeMidnight, calendar: calendar))
    }

    func testCompletionExpiresAtLocalMidnightEvenWhenLessThan24HoursOld() {
        var state = TaskMutationState()
        let task = task("late")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 23, 59, 59))

        let midnight = date(19, 0, 0)
        state.expireCompletedTasks(at: midnight, calendar: calendar)
        state.expireCompletedTasks(at: midnight, calendar: calendar)

        XCTAssertFalse(state.canUndo(task.key))
        XCTAssertTrue(state.undoRecords.isEmpty)
        XCTAssertFalse(state.beginUndo(for: task.key, at: midnight, calendar: calendar))
    }

    func testExpiryPreservesTodaysCompletionsIncludingOverdueTasks() {
        var state = TaskMutationState()
        let yesterday = task("yesterday")
        let overdue = task("overdue", due: "2026-12-15")
        XCTAssertTrue(state.beginCompletion(for: yesterday.key))
        state.completionSucceeded(yesterday, at: date(18, 23, 59))
        XCTAssertTrue(state.beginCompletion(for: overdue.key))
        state.completionSucceeded(overdue, at: date(19, 0, 0))

        let now = date(19, 9, 0)
        state.expireCompletedTasks(at: now, calendar: calendar)

        XCTAssertEqual(Set(state.undoRecords.keys), [overdue.key])
        XCTAssertTrue(state.beginUndo(for: overdue.key, at: now, calendar: calendar))
        XCTAssertFalse(state.beginUndo(for: yesterday.key, at: now, calendar: calendar))
    }

    func testNewUndoIsRejectedAfterMidnightBeforeScheduledCleanup() {
        var state = TaskMutationState()
        let task = task("expired")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 21, 0))

        XCTAssertFalse(state.beginUndo(for: task.key, at: date(19, 0, 0), calendar: calendar))
        XCTAssertFalse(state.isInFlight(task.key))
    }

    func testInFlightUndoCanSucceedAfterCompletedRowExpires() {
        var state = TaskMutationState()
        let task = task("undo-success")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 23, 58))
        XCTAssertTrue(state.beginUndo(for: task.key, at: date(18, 23, 59), calendar: calendar))

        state.expireCompletedTasks(at: date(19, 0, 0), calendar: calendar)
        XCTAssertTrue(state.undoRecords.isEmpty)
        XCTAssertTrue(state.isInFlight(task.key))
        state.undoSucceeded(task.key)

        XCTAssertFalse(state.isInFlight(task.key))
        XCTAssertFalse(state.canUndo(task.key))
        XCTAssertTrue(state.beginCompletion(for: task.key))
    }

    func testExpiredUndoFailureDoesNotLeaveRetryFlagForReopenedTask() {
        var state = TaskMutationState()
        let task = task("expired-failure")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 23, 58))
        XCTAssertTrue(state.beginUndo(for: task.key, at: date(18, 23, 59), calendar: calendar))
        state.undoFailed(task.key)
        XCTAssertTrue(state.isFailed(task.key))

        state.expireCompletedTasks(at: date(19, 0, 0), calendar: calendar)

        XCTAssertFalse(state.canUndo(task.key))
        XCTAssertFalse(state.isFailed(task.key), "An expired undo must not mark a later reopened task for retry")
    }

    func testExpiredFailedUndoRejectedBeforeCleanupClearsRetryFlag() {
        var state = TaskMutationState()
        let task = task("expired-before-cleanup")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 23, 58))
        XCTAssertTrue(state.beginUndo(for: task.key, at: date(18, 23, 59), calendar: calendar))
        state.undoFailed(task.key)
        XCTAssertTrue(state.isFailed(task.key))

        XCTAssertFalse(state.beginUndo(for: task.key, at: date(19, 0, 0), calendar: calendar))
        XCTAssertFalse(state.isFailed(task.key))
    }

    func testInFlightUndoFailureDoesNotRestoreExpiredCompletedRow() {
        var state = TaskMutationState()
        let task = task("undo-failure")
        XCTAssertTrue(state.beginCompletion(for: task.key))
        state.completionSucceeded(task, at: date(18, 23, 58))
        XCTAssertTrue(state.beginUndo(for: task.key, at: date(18, 23, 59), calendar: calendar))

        let midnight = date(19, 0, 0)
        state.expireCompletedTasks(at: midnight, calendar: calendar)
        XCTAssertTrue(state.undoRecords.isEmpty)
        XCTAssertTrue(state.isInFlight(task.key))
        state.undoFailed(task.key)

        XCTAssertFalse(state.isInFlight(task.key))
        XCTAssertFalse(state.canUndo(task.key))
        XCTAssertFalse(state.isFailed(task.key), "A failed undo after its row expires cannot be retried")
        XCTAssertFalse(state.beginUndo(for: task.key, at: midnight, calendar: calendar))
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
