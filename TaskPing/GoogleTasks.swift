import Foundation

struct GoogleTaskListPage: Decodable {
    struct Item: Decodable {
        let id: String
    }
    let items: [Item]?
    let nextPageToken: String?
}

struct GoogleTaskKey: Hashable, Sendable {
    let listID: String
    let taskID: String
}

/// First valid `HH:mm` reminder tag in a text field, including the range of the
/// matched text so the editor can replace the effective tag in place. The
/// grammar matches the original reminder matching: a time counts only when it
/// is bounded by string edges or characters that are not letters, digits, or
/// colons.
struct TaskTimeTag: Hashable, Sendable {
    let minute: Int
    let range: Range<String.Index>

    static func first(in text: String?) -> TaskTimeTag? {
        guard let text else { return nil }
        // Regex literals are compiled at build time; keep them local because
        // Regex is not Sendable for a shared static.
        let pattern = /(?:^|[^\p{L}\p{N}:])((?:[01][0-9]|2[0-3]):[0-5][0-9])(?:$|[^\p{L}\p{N}:])/
        guard let match = text.firstMatch(of: pattern) else { return nil }
        let digits = String(match.1)
        guard let hour = Int(digits.prefix(2)), let minute = Int(digits.suffix(2)) else { return nil }
        // Capture 1 holds exactly the tag's digits, so its indices bound the
        // tag without any surrounding boundary character.
        return TaskTimeTag(minute: hour * 60 + minute, range: match.1.startIndex..<match.1.endIndex)
    }
}

struct GoogleTasksPage: Decodable {
    struct Item: Decodable, Identifiable {
        let id: String
        let title: String?
        let status: String
        let due: String?
        var notes: String?
        var listID = ""

        private enum CodingKeys: String, CodingKey {
            case id, title, status, due, notes
        }

        var key: GoogleTaskKey { GoogleTaskKey(listID: listID, taskID: id) }
        var displayTitle: String { displayTitle(in: .english) }

        func displayTitle(in language: TaskPingLanguage) -> String {
            let title = title ?? ""
            return title.isEmpty ? language.text("Untitled task") : title
        }

        var displayNotes: String? {
            guard let notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return notes
        }

        func dueGroup(on day: DateComponents) -> TaskDueGroup? {
            guard status == "needsAction", let due, due.count >= 10,
                  due[due.index(due.startIndex, offsetBy: 4)] == "-",
                  due[due.index(due.startIndex, offsetBy: 7)] == "-",
                  let year = Int(due.prefix(4)), let month = Int(due.dropFirst(5).prefix(2)),
                  let dayOfMonth = Int(due.dropFirst(8).prefix(2)),
                  (1...12).contains(month), (1...31).contains(dayOfMonth),
                  let currentYear = day.year, let currentMonth = day.month,
                  let currentDay = day.day else { return nil }
            let taskDate = (year, month, dayOfMonth)
            let currentDate = (currentYear, currentMonth, currentDay)
            if taskDate == currentDate { return .today }
            return taskDate < currentDate ? .overdue : nil
        }
    }
    let items: [Item]?
    let nextPageToken: String?
}

enum TaskDueGroup {
    case today
    case overdue
}

enum GoogleTasksClient {
    static func openTasks(accessToken: String, now: Date = .now, calendar: Calendar = .current) async throws -> [GoogleTasksPage.Item] {
        var lists: [GoogleTaskListPage.Item] = []
        var listPageToken: String?
        repeat {
            var components = URLComponents(string: "https://tasks.googleapis.com/tasks/v1/users/@me/lists")!
            components.queryItems = [URLQueryItem(name: "maxResults", value: "100")]
            if let listPageToken { components.queryItems?.append(URLQueryItem(name: "pageToken", value: listPageToken)) }
            var request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData)
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GoogleTasksError.requestFailed }
            if status == 401 { throw GoogleTasksError.unauthorized }
            guard status == 200 else { throw GoogleTasksError.requestFailed }
            let page = try JSONDecoder().decode(GoogleTaskListPage.self, from: data)
            lists += page.items ?? []
            listPageToken = page.nextPageToken
        } while listPageToken != nil
        var allTasks: [GoogleTasksPage.Item] = []
        for list in lists {
            var pageToken: String?
            repeat {
                var components = URLComponents(string: "https://tasks.googleapis.com/tasks/v1/lists/\(list.id)/tasks")!
                components.queryItems = [
                    URLQueryItem(name: "maxResults", value: "100"),
                    URLQueryItem(name: "showCompleted", value: "false"),
                    URLQueryItem(name: "showHidden", value: "false")
                ]
                if let pageToken { components.queryItems?.append(URLQueryItem(name: "pageToken", value: pageToken)) }
                var request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData)
                request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GoogleTasksError.requestFailed }
                if status == 401 { throw GoogleTasksError.unauthorized }
                guard status == 200 else { throw GoogleTasksError.requestFailed }
                let page = try JSONDecoder().decode(GoogleTasksPage.self, from: data)
                allTasks += (page.items ?? []).map { item in
                    var task = item
                    task.listID = list.id
                    return task
                }
                pageToken = page.nextPageToken
            } while pageToken != nil
        }
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        return allTasks.filter { $0.dueGroup(on: today) != nil }
    }
}

enum GoogleTasksError: Error {
    case requestFailed
    case unauthorized
}

enum TaskWriteStatus: String, Sendable {
    case completed
    case needsAction
}

enum GoogleTasksWritebackError: Error, Equatable {
    case unauthorized
    case requestFailed(Int)
    case invalidReminderMinute
}

struct TaskRescheduleRequest: Sendable {
    let dueDate: Date
    let reminderMinute: Int?
}

enum GoogleTasksWriteback {
    static func setStatus(
        key: GoogleTaskKey,
        status: TaskWriteStatus,
        accessToken: String,
        request: (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }
    ) async throws {
        var urlRequest = URLRequest(url: URL(string: "https://tasks.googleapis.com/tasks/v1/lists/\(key.listID)/tasks/\(key.taskID)")!)
        urlRequest.httpMethod = "PATCH"
        urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(["status": status.rawValue])
        let (_, response) = try await request(urlRequest)
        let code = (response as? HTTPURLResponse)?.statusCode ?? -1
        if code == 401 { throw GoogleTasksWritebackError.unauthorized }
        guard code == 200 else { throw GoogleTasksWritebackError.requestFailed(code) }
    }

    /// Writes one partial PATCH with the new due date and, when a reminder
    /// time is selected, the effective tag replaced in its original field.
    /// Date-only edits, and a selection whose tag text already matches the
    /// effective tag, omit title and notes. The confirmed response is decoded
    /// and keeps the task's list identity; unrelated fields are untouched.
    static func reschedule(
        task: GoogleTasksPage.Item,
        to request: TaskRescheduleRequest,
        accessToken: String,
        calendar: Calendar = .current,
        request executor: (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }
    ) async throws -> GoogleTasksPage.Item {
        var fields: [String: String] = ["due": dueString(for: request.dueDate, calendar: calendar)]
        if let reminderMinute = request.reminderMinute {
            guard (0..<24 * 60).contains(reminderMinute) else { throw GoogleTasksWritebackError.invalidReminderMinute }
            let tag = String(format: "%02d:%02d", reminderMinute / 60, reminderMinute % 60)
            if let title = task.title, let match = TaskTimeTag.first(in: title) {
                // An already-identical tag needs no rewrite; keep the PATCH date-only.
                if String(title[match.range]) != tag {
                    var updated = title
                    updated.replaceSubrange(match.range, with: tag)
                    fields["title"] = updated
                }
            } else if let notes = task.notes, let match = TaskTimeTag.first(in: notes) {
                if String(notes[match.range]) != tag {
                    var updated = notes
                    updated.replaceSubrange(match.range, with: tag)
                    fields["notes"] = updated
                }
            } else {
                let title = task.title ?? ""
                fields["title"] = title.isEmpty ? tag : "\(title) \(tag)"
            }
        }
        var urlRequest = URLRequest(url: URL(string: "https://tasks.googleapis.com/tasks/v1/lists/\(task.listID)/tasks/\(task.id)")!)
        urlRequest.httpMethod = "PATCH"
        urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: fields)
        let (data, response) = try await executor(urlRequest)
        let code = (response as? HTTPURLResponse)?.statusCode ?? -1
        if code == 401 { throw GoogleTasksWritebackError.unauthorized }
        guard code == 200 else { throw GoogleTasksWritebackError.requestFailed(code) }
        var confirmed = try JSONDecoder().decode(GoogleTasksPage.Item.self, from: data)
        confirmed.listID = task.listID
        return confirmed
    }

    /// Formats the selected local calendar date as the Google date-only form,
    /// without shifting the calendar date through UTC conversion.
    static func dueString(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02dT00:00:00.000Z", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

enum WritebackRetry {
    @MainActor
    static func perform(
        attempt: @MainActor () async throws -> Void,
        refresh: @MainActor () async throws -> Void
    ) async throws {
        do {
            try await attempt()
        } catch GoogleTasksWritebackError.unauthorized {
            try await refresh()
            try await attempt()
        }
    }
}

struct TaskMutationState: Sendable {
    struct UndoRecord: Sendable {
        let task: GoogleTasksPage.Item
        let confirmedAt: Date
    }

    /// Which mutation last failed for a task, so the row can decide whether
    /// its retry affordance applies to the status change or to a reschedule.
    enum FailureKind: Sendable {
        case status
        case reschedule
    }

    private(set) var inFlight: Set<GoogleTaskKey> = []
    private(set) var undoRecords: [GoogleTaskKey: UndoRecord] = [:]
    private(set) var failed: [GoogleTaskKey: FailureKind] = [:]
    /// Counts confirmed and started mutation transitions. A list refresh that
    /// captured an older revision must not overwrite locally confirmed state.
    private(set) var revision = 0

    func isInFlight(_ key: GoogleTaskKey) -> Bool {
        inFlight.contains(key)
    }

    func isFailed(_ key: GoogleTaskKey) -> Bool {
        failed[key] != nil
    }

    func failureKind(_ key: GoogleTaskKey) -> FailureKind? {
        failed[key]
    }

    func canUndo(_ key: GoogleTaskKey) -> Bool {
        undoRecords[key] != nil
    }

    mutating func beginCompletion(for key: GoogleTaskKey) -> Bool {
        guard !inFlight.contains(key), undoRecords[key] == nil else { return false }
        inFlight.insert(key)
        failed.removeValue(forKey: key)
        revision += 1
        return true
    }

    mutating func completionSucceeded(_ task: GoogleTasksPage.Item, at: Date = .now) {
        let key = task.key
        inFlight.remove(key)
        failed.removeValue(forKey: key)
        undoRecords[key] = UndoRecord(task: task, confirmedAt: at)
        revision += 1
    }

    mutating func completionFailed(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed[key] = .status
        revision += 1
    }

    mutating func beginReschedule(for key: GoogleTaskKey) -> Bool {
        guard !inFlight.contains(key), undoRecords[key] == nil else { return false }
        inFlight.insert(key)
        failed.removeValue(forKey: key)
        revision += 1
        return true
    }

    mutating func rescheduleSucceeded(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed.removeValue(forKey: key)
        revision += 1
    }

    mutating func rescheduleFailed(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed[key] = .reschedule
        revision += 1
    }

    mutating func beginUndo(for key: GoogleTaskKey, at: Date = .now, calendar: Calendar = .current) -> Bool {
        guard !inFlight.contains(key), let record = undoRecords[key] else { return false }
        guard calendar.isDate(record.confirmedAt, inSameDayAs: at) else {
            // The undo window is gone for good; drop any failure flag that
            // would otherwise offer a retry the task can never take again.
            undoRecords.removeValue(forKey: key)
            failed.removeValue(forKey: key)
            return false
        }
        inFlight.insert(key)
        failed.removeValue(forKey: key)
        revision += 1
        return true
    }

    mutating func undoSucceeded(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed.removeValue(forKey: key)
        undoRecords.removeValue(forKey: key)
        revision += 1
    }

    mutating func undoFailed(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        // Even when expiry already removed the record, the settled failure is
        // mutation activity: bump the revision so a stale refresh cannot land.
        revision += 1
        // If expiry already removed the row while the undo was in flight,
        // there is nothing left to retry; do not resurrect a failure flag.
        guard undoRecords[key] != nil else { return }
        failed[key] = .status
    }

    /// Whether any undo record is already outside its confirmation day as of
    /// `at`. Non-mutating, so callers can skip expiry without republishing
    /// unchanged state.
    func hasTasksExpiring(at: Date, calendar: Calendar) -> Bool {
        undoRecords.values.contains { !calendar.isDate($0.confirmedAt, inSameDayAs: at) }
    }

    mutating func expireCompletedTasks(at: Date = .now, calendar: Calendar = .current) {
        let expiredKeys = undoRecords.filter { !calendar.isDate($0.value.confirmedAt, inSameDayAs: at) }.keys
        for key in expiredKeys {
            undoRecords.removeValue(forKey: key)
            // A failure flag left behind by a same-day undo would advertise a
            // retry for a task that is no longer undoable.
            failed.removeValue(forKey: key)
        }
    }
}
