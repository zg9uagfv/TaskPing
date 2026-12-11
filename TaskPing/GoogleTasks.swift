import Foundation

struct GoogleTaskListPage: Decodable {
    struct Item: Decodable {
        let id: String
        let title: String
    }
    let items: [Item]?
    let nextPageToken: String?
}

struct GoogleTasksPage: Decodable {
    struct Item: Decodable, Identifiable {
        let id: String
        let title: String
        let status: String
        let due: String?
        var displayTitle: String { title.isEmpty ? "Untitled task" : title }
    }
    let items: [Item]?
    let nextPageToken: String?
}

enum GoogleTasksClient {
    static func todayTasks(accessToken: String, now: Date = .now, calendar: Calendar = .current) async throws -> [GoogleTasksPage.Item] {
        var lists: [GoogleTaskListPage.Item] = []
        var listPageToken: String?
        repeat {
            var components = URLComponents(string: "https://tasks.googleapis.com/tasks/v1/users/@me/lists")!
            components.queryItems = [URLQueryItem(name: "maxResults", value: "100")]
            if let listPageToken { components.queryItems?.append(URLQueryItem(name: "pageToken", value: listPageToken)) }
            var request = URLRequest(url: components.url!)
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
                var request = URLRequest(url: components.url!)
                request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GoogleTasksError.requestFailed }
                if status == 401 { throw GoogleTasksError.unauthorized }
                guard status == 200 else { throw GoogleTasksError.requestFailed }
                let page = try JSONDecoder().decode(GoogleTasksPage.self, from: data)
                allTasks += page.items ?? []
                pageToken = page.nextPageToken
            } while pageToken != nil
        }
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        return allTasks.filter { task in
            guard task.status == "needsAction", let due = task.due, due.count >= 10,
                  due[due.index(due.startIndex, offsetBy: 4)] == "-",
                  due[due.index(due.startIndex, offsetBy: 7)] == "-",
                  let year = Int(due.prefix(4)), let month = Int(due.dropFirst(5).prefix(2)),
                  let day = Int(due.dropFirst(8).prefix(2)) else { return false }
            return year == today.year && month == today.month && day == today.day
        }
    }
}

enum GoogleTasksError: Error {
    case requestFailed
    case unauthorized
}
