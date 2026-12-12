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
    private(set) var inFlight: Set<GoogleTaskKey> = []
    private(set) var undoRecords: [GoogleTaskKey: GoogleTasksPage.Item] = [:]
    private(set) var failed: Set<GoogleTaskKey> = []

    func isInFlight(_ key: GoogleTaskKey) -> Bool {
        inFlight.contains(key)
    }

    func isFailed(_ key: GoogleTaskKey) -> Bool {
        failed.contains(key)
    }

    func canUndo(_ key: GoogleTaskKey) -> Bool {
        undoRecords[key] != nil
    }

    mutating func beginCompletion(for key: GoogleTaskKey) -> Bool {
        guard !inFlight.contains(key), undoRecords[key] == nil else { return false }
        inFlight.insert(key)
        failed.remove(key)
        return true
    }

    mutating func completionSucceeded(_ task: GoogleTasksPage.Item) {
        let key = task.key
        inFlight.remove(key)
        failed.remove(key)
        undoRecords[key] = task
    }

    mutating func completionFailed(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed.insert(key)
    }

    mutating func beginUndo(for key: GoogleTaskKey) -> Bool {
        guard !inFlight.contains(key), undoRecords[key] != nil else { return false }
        inFlight.insert(key)
        failed.remove(key)
        return true
    }

    mutating func undoSucceeded(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed.remove(key)
        undoRecords.removeValue(forKey: key)
    }

    mutating func undoFailed(_ key: GoogleTaskKey) {
        inFlight.remove(key)
        failed.insert(key)
    }
}
