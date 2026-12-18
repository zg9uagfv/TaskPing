import AppKit
import CryptoKit
import Darwin
import Foundation
import Security

private final class ContinuationGate: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false

    func runOnce(_ action: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return }
        completed = true
        action()
    }
}

/// Loopback HTTP server for the OAuth redirect. NWListener fails with EINVAL on
/// some macOS builds, so the callback uses a plain BSD socket instead.
private final class LocalCallbackServer: @unchecked Sendable {
    private let lock = NSLock()
    private var listenFD: Int32 = -1
    private var clientFD: Int32 = -1
    let port: UInt16

    init() throws {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw GoogleOAuthError.listenerFailedDetail("socket failed: \(errno)") }
        var reuse: Int32 = 1
        withUnsafePointer(to: &reuse) { value in
            _ = setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, value, socklen_t(MemoryLayout<Int32>.size))
        }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        _ = "127.0.0.1".withCString { inet_pton(AF_INET, $0, &address.sin_addr) }
        address.sin_port = 0
        let bound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else {
            Darwin.close(fd)
            throw GoogleOAuthError.listenerFailedDetail("bind failed: \(errno)")
        }
        guard listen(fd, 8) == 0 else {
            Darwin.close(fd)
            throw GoogleOAuthError.listenerFailedDetail("listen failed: \(errno)")
        }
        var actual = sockaddr_in()
        actual.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let resolved = withUnsafeMutablePointer(to: &actual) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &length)
            }
        }
        guard resolved == 0 else {
            Darwin.close(fd)
            throw GoogleOAuthError.listenerFailedDetail("getsockname failed: \(errno)")
        }
        listenFD = fd
        port = UInt16(bigEndian: actual.sin_port)
    }

    func receiveCallback(expectedState: String) async throws -> URL {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let gate = ContinuationGate()
                DispatchQueue.global(qos: .userInitiated).async {
                    let serverFD = self.lock.withLock { self.listenFD }
                    let clientFD = accept(serverFD, nil, nil)
                    guard clientFD >= 0 else {
                        gate.runOnce { continuation.resume(throwing: CancellationError()) }
                        return
                    }
                    self.lock.withLock { self.clientFD = clientFD }
                    let request = Self.readRequest(clientFD)
                    let callback = Self.parseCallback(request, expectedState: expectedState)
                    Self.respond(clientFD)
                    Darwin.close(clientFD)
                    self.lock.withLock { self.clientFD = -1 }
                    if let callback {
                        gate.runOnce { continuation.resume(returning: callback) }
                    } else {
                        gate.runOnce { continuation.resume(throwing: GoogleOAuthError.invalidCallback) }
                    }
                }
            }
        } onCancel: {
            self.close()
        }
    }

    func close() {
        let fds = lock.withLock { () -> (Int32, Int32) in
            let current = (listenFD, clientFD)
            listenFD = -1
            clientFD = -1
            return current
        }
        if fds.0 >= 0 { Darwin.close(fds.0) }
        if fds.1 >= 0 { Darwin.close(fds.1) }
    }

    private static func readRequest(_ fd: Int32) -> String {
        var buffer = [UInt8](repeating: 0, count: 8192)
        var count = 0
        while count < buffer.count {
            let received = buffer.withUnsafeMutableBytes { raw in
                recv(fd, raw.baseAddress!.advanced(by: count), raw.count - count, 0)
            }
            if received <= 0 { break }
            count += received
            if let text = String(bytes: buffer[0..<count], encoding: .utf8), text.contains("\r\n\r\n") { break }
        }
        return String(bytes: buffer[0..<count], encoding: .utf8) ?? ""
    }

    private static func parseCallback(_ request: String, expectedState: String) -> URL? {
        guard let firstLine = request.components(separatedBy: "\r\n").first,
              let path = firstLine.split(separator: " ").dropFirst().first,
              let components = URLComponents(string: "http://127.0.0.1\(path)"),
              components.path == "/oauth/callback",
              components.queryItems?.first(where: { $0.name == "state" })?.value == expectedState,
              let callback = URL(string: "http://127.0.0.1\(path)") else { return nil }
        return callback
    }

    private static func respond(_ fd: Int32) {
        let body = TaskPingLanguage.current().text("Authorization complete. You can return to TaskPing.")
        let response = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
        _ = response.withCString { Darwin.send(fd, $0, strlen($0), 0) }
    }
}

struct OAuthClientID: RawRepresentable, Sendable {
    let rawValue: String

    init?(rawValue: String) {
        guard rawValue.hasSuffix(".apps.googleusercontent.com"), !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

struct OAuthAttempt: Sendable {
    let state: String
    let verifier: String
    let challenge: String

    init() {
        let verifier = Self.randomURLSafeString(byteCount: 32)
        self.verifier = verifier
        self.state = Self.randomURLSafeString(byteCount: 32)
        self.challenge = Data(SHA256.hash(data: Data(verifier.utf8)))
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func randomURLSafeString(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "Secure random generation failed")
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

struct GoogleOAuthConfiguration: Sendable {
    let clientID: OAuthClientID
    let clientSecret: String
    let scope = "https://www.googleapis.com/auth/tasks"

    init?(bundle: Bundle = .main) {
        let idFromInfo = bundle.object(forInfoDictionaryKey: "GoogleOAuthClientID") as? String
        #if SWIFT_PACKAGE
        let resourceBundle = Bundle.module
        #else
        let resourceBundle = bundle
        #endif
        let idValue = idFromInfo ?? Self.textResource("GoogleOAuthClientID", in: resourceBundle)
        guard let idValue, let clientID = OAuthClientID(rawValue: idValue),
              let secretValue = Self.textResource("GoogleOAuthClientSecret", in: resourceBundle),
              !secretValue.isEmpty else { return nil }
        self.clientID = clientID
        self.clientSecret = secretValue
    }

    private static func textResource(_ name: String, in bundle: Bundle) -> String? {
        bundle.url(forResource: name, withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}

enum GoogleOAuthError: Error {
    case missingClientID
    case listenerFailed
    case listenerFailedDetail(String)
    case browserOpenFailed
    case invalidCallback
    case authorizationDenied
    case tokenExchangeFailed
    case tokenEndpointRejected(Int)
    case networkUnavailable
}

extension GoogleOAuthError: LocalizedError {
    var errorDescription: String? { text(in: TaskPingLanguage.current()) }

    func text(in language: TaskPingLanguage) -> String {
        switch self {
        case .missingClientID:
            language.text("Google OAuth client ID is missing.")
        case .listenerFailed:
            language.text("Could not start the local sign-in callback.")
        case .listenerFailedDetail(let detail):
            language.text("Could not start the local sign-in callback (%@).", detail)
        case .browserOpenFailed:
            language.text("The local callback is ready, but macOS could not open the system browser.")
        case .invalidCallback:
            language.text("Google returned an invalid sign-in callback.")
        case .authorizationDenied:
            language.text("Google authorization was cancelled or denied.")
        case .tokenExchangeFailed:
            language.text("Could not decode Google's token response.")
        case .tokenEndpointRejected(let status):
            language.text("Google token endpoint rejected the request (HTTP %lld). Check the OAuth client and redirect URI configuration.", status)
        case .networkUnavailable:
            language.text("Could not reach Google. Check your network and retry.")
        }
    }
}

enum TaskPingStatus: ExpressibleByStringLiteral {
    case upToDate
    case message(String)
    case signInError(GoogleOAuthError)
    case systemError(String)

    init(stringLiteral: String) { self = .message(stringLiteral) }

    func text(in language: TaskPingLanguage) -> String {
        switch self {
        case .upToDate: language.text("Tasks are up to date")
        case .message(let message): language.text(message)
        case .signInError(let error): error.text(in: language)
        case .systemError(let detail): detail
        }
    }
}

struct GoogleTokenResponse: Decodable, Sendable {
    let access_token: String
    let expires_in: Int
    let refresh_token: String?
    let token_type: String
}

struct AccessToken: Sendable {
    let value: String
    let expiresAt: Date
}

final class RefreshTokenKeychain {
    private let service = "com.taskping.google"
    private let account = "refresh-token"

    func save(_ token: String) throws {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let update = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if update == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let status = SecItemAdd(insert as CFDictionary, nil)
            guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        } else if update != errSecSuccess {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(update))
        }
    }

    func load() throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return String(data: data, encoding: .utf8)
    }

    func delete() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}

@MainActor
final class GoogleOAuthClient: ObservableObject {
    @Published private(set) var isSignedIn = false
    @Published private(set) var hasStoredSession = false
    @Published private(set) var status: TaskPingStatus = "Not connected"
    @Published private(set) var isLoadingTasks = false
    @Published private var pendingAuthorizationURL: URL?
    @Published private(set) var tasks: [GoogleTasksPage.Item] = []
    @Published private(set) var mutation = TaskMutationState()

    var isWaitingForBrowser: Bool { pendingAuthorizationURL != nil }

    var undoableTasks: [GoogleTasksPage.Item] {
        mutation.undoRecords.values.map(\.task).sorted { $0.displayTitle < $1.displayTitle }
    }

    private let keychain = RefreshTokenKeychain()
    private var callbackServer: LocalCallbackServer?
    private var currentAttempt: OAuthAttempt?
    private var accessToken: AccessToken?
    private var refreshToken: String?
    private var hasLoadedTasks = false

    init() {
        hasStoredSession = (try? keychain.load()) != nil
        isSignedIn = hasStoredSession
        status = hasStoredSession ? "Ready to load tasks" : "Not connected"
    }

    init(testingSignedIn: Bool, tasks: [GoogleTasksPage.Item] = []) {
        self.hasStoredSession = testingSignedIn
        self.isSignedIn = testingSignedIn
        self.tasks = tasks
        self.status = testingSignedIn ? .upToDate : "Not connected"
    }

    func signIn() async {
        if let url = pendingAuthorizationURL {
            status = NSWorkspace.shared.open(url)
                ? "Finish signing in with Google in your browser."
                : .signInError(.browserOpenFailed)
            return
        }
        guard let configuration = GoogleOAuthConfiguration() else {
            status = "Google OAuth client ID is not configured."
            return
        }
        guard !isLoadingTasks else { return }
        isLoadingTasks = true
        defer { isLoadingTasks = false }
        status = "Loading tasks…"
        do {
            if try keychain.load() != nil {
                _ = try await validAccessToken(using: configuration)
            } else {
                try await authorize(using: configuration)
            }
            isSignedIn = true
            status = "Loading tasks…"
            try await loadTasks(using: configuration)
        } catch is CancellationError {
            status = "Sign-in cancelled"
        } catch GoogleOAuthError.authorizationDenied {
            isSignedIn = false
            hasStoredSession = false
            status = "Google authorization was cancelled or denied."
        } catch let error as GoogleOAuthError {
            status = .signInError(error)
        } catch {
            status = .systemError(error.localizedDescription)
        }
    }

    func restoreSession() async {
        guard hasStoredSession, !hasLoadedTasks else { return }
        await signIn()
    }

    @discardableResult
    func refreshTasks() async -> Bool {
        guard let configuration = GoogleOAuthConfiguration() else { status = "OAuth client ID is missing"; return false }
        guard !isLoadingTasks else { return false }
        isLoadingTasks = true
        defer { isLoadingTasks = false }
        status = "Loading tasks…"
        do {
            try await loadTasks(using: configuration)
            return true
        } catch GoogleOAuthError.authorizationDenied {
            status = "Authorization expired. Sign in again."
            isSignedIn = false
            hasStoredSession = false
        } catch {
            status = "Tasks may be stale. Check your connection and retry."
        }
        return false
    }

    func completeTask(_ task: GoogleTasksPage.Item) async {
        let key = task.key
        guard mutation.beginCompletion(for: key) else { return }
        await write(task, key: key, status: .completed)
    }

    /// Saves a reschedule request after Google confirms it. Returns whether the
    /// confirmed task replaced the local copy. The latest list copy wins over
    /// the editor's snapshot so stale titles or notes are never rewritten.
    @discardableResult
    func rescheduleTask(_ task: GoogleTasksPage.Item, to request: TaskRescheduleRequest) async -> Bool {
        let key = task.key
        guard mutation.beginReschedule(for: key) else { return false }
        guard let configuration = GoogleOAuthConfiguration() else {
            mutation.rescheduleFailed(key)
            status = "OAuth client ID is missing"
            return false
        }
        guard let latest = tasks.first(where: { $0.key == key }) else {
            mutation.rescheduleFailed(key)
            status = .message("Task is no longer in the list. Refresh and retry.")
            return false
        }
        var confirmed: GoogleTasksPage.Item?
        do {
            try await WritebackRetry.perform {
                let token = try await self.validAccessToken(using: configuration)
                confirmed = try await GoogleTasksWriteback.reschedule(task: latest, to: request, accessToken: token)
            } refresh: {
                _ = try await self.refreshAccessToken(using: configuration)
            }
            guard let confirmed else {
                mutation.rescheduleFailed(key)
                status = .message("Could not update task. Retry.")
                return false
            }
            if let index = tasks.firstIndex(where: { $0.key == confirmed.key }) {
                tasks[index] = confirmed
            } else {
                tasks.append(confirmed)
            }
            mutation.rescheduleSucceeded(key)
            status = "Task rescheduled"
            return true
        } catch {
            handleRescheduleError(error, for: key)
            return false
        }
    }

    func handleRescheduleError(_ error: Error, for key: GoogleTaskKey) {
        if Self.requiresReauthentication(for: error) {
            mutation.rescheduleFailed(key)
            status = .message("Authorization expired. Sign in again.")
            isSignedIn = false
            hasStoredSession = false
        } else {
            mutation.rescheduleFailed(key)
            status = .message("Could not update task. Retry.")
        }
    }

    static func requiresReauthentication(for error: Error) -> Bool {
        if let writebackError = error as? GoogleTasksWritebackError, writebackError == .unauthorized {
            return true
        }
        if case GoogleOAuthError.authorizationDenied = error {
            return true
        }
        return false
    }

    func undoCompletion(_ task: GoogleTasksPage.Item) async {
        let key = task.key
        guard mutation.beginUndo(for: key) else { return }
        await write(task, key: key, status: .needsAction)
    }

    /// Local-only cleanup: drop completed rows confirmed before the current
    /// local day. Never calls Google; expiry must not change remote state.
    /// Only mutates `mutation` when a record actually expires, so periodic
    /// ticks do not republish unchanged state to observers.
    func expireCompletedTasks(at: Date = .now, calendar: Calendar = .current) {
        guard mutation.hasTasksExpiring(at: at, calendar: calendar) else { return }
        mutation.expireCompletedTasks(at: at, calendar: calendar)
    }

    private func write(_ task: GoogleTasksPage.Item, key: GoogleTaskKey, status: TaskWriteStatus) async {
        guard let configuration = GoogleOAuthConfiguration() else {
            failWrite(key, status: status, message: "OAuth client ID is missing")
            return
        }
        do {
            try await WritebackRetry.perform {
                let token = try await self.validAccessToken(using: configuration)
                try await GoogleTasksWriteback.setStatus(key: key, status: status, accessToken: token)
            } refresh: {
                _ = try await self.refreshAccessToken(using: configuration)
            }
            switch status {
            case .completed:
                tasks.removeAll { $0.key == key }
                mutation.completionSucceeded(task)
                self.status = "Task completed"
            case .needsAction:
                if !tasks.contains(where: { $0.key == key }) { tasks.append(task) }
                mutation.undoSucceeded(key)
                self.status = "Completion undone"
            }
        } catch {
            handleStatusWriteError(error, for: key, status: status)
        }
    }

    func handleStatusWriteError(_ error: Error, for key: GoogleTaskKey, status: TaskWriteStatus) {
        if Self.requiresReauthentication(for: error) {
            failWrite(key, status: status, message: "Authorization expired. Sign in again.")
            isSignedIn = false
            hasStoredSession = false
        } else {
            failWrite(key, status: status, message: "Could not update task. Retry.")
        }
    }

    private func failWrite(_ key: GoogleTaskKey, status: TaskWriteStatus, message: String) {
        switch status {
        case .completed: mutation.completionFailed(key)
        case .needsAction: mutation.undoFailed(key)
        }
        self.status = .message(message)
    }

    private func loadTasks(using configuration: GoogleOAuthConfiguration) async throws {
        // A refresh that started before a confirmed mutation must not restore
        // the pre-edit state; skip its result if mutation activity happened.
        let capturedRevision = mutation.revision
        let token = try await validAccessToken(using: configuration)
        let fetched: [GoogleTasksPage.Item]
        do {
            fetched = try await GoogleTasksClient.openTasks(accessToken: token)
        } catch GoogleTasksError.unauthorized {
            let refreshed = try await refreshAccessToken(using: configuration)
            fetched = try await GoogleTasksClient.openTasks(accessToken: refreshed)
        }
        guard mutation.revision == capturedRevision else { return }
        tasks = fetched
        hasLoadedTasks = true
        status = tasks.isEmpty ? "No tasks due today or overdue" : .upToDate
    }

    private func authorize(using configuration: GoogleOAuthConfiguration) async throws {
        let attempt = OAuthAttempt()
        currentAttempt = attempt
        let server = try LocalCallbackServer()
        callbackServer = server
        defer {
            server.close()
            if callbackServer === server { callbackServer = nil }
            currentAttempt = nil
            pendingAuthorizationURL = nil
        }

        let redirectURI = URL(string: "http://127.0.0.1:\(server.port)/oauth/callback")!
        var authorization = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        authorization.queryItems = [
            URLQueryItem(name: "client_id", value: configuration.clientID.rawValue),
            URLQueryItem(name: "redirect_uri", value: redirectURI.absoluteString),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: configuration.scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "state", value: attempt.state),
            URLQueryItem(name: "code_challenge", value: attempt.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        guard let authorizationURL = authorization.url else { throw GoogleOAuthError.listenerFailed }
        guard NSWorkspace.shared.open(authorizationURL) else { throw GoogleOAuthError.browserOpenFailed }
        pendingAuthorizationURL = authorizationURL
        status = "Finish signing in with Google in your browser."
        let callback = try await withThrowingTaskGroup(of: URL.self) { group in
            group.addTask { try await server.receiveCallback(expectedState: attempt.state) }
            group.addTask {
                try await Task.sleep(for: .seconds(300))
                throw CancellationError()
            }
            guard let result = try await group.next() else { throw GoogleOAuthError.invalidCallback }
            group.cancelAll()
            return result
        }
        pendingAuthorizationURL = nil
        guard let components = URLComponents(url: callback, resolvingAgainstBaseURL: false),
              components.queryItems?.first(where: { $0.name == "state" })?.value == attempt.state,
              components.queryItems?.first(where: { $0.name == "error" }) == nil,
              let code = components.queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GoogleOAuthError.authorizationDenied
        }
        let tokens = try await exchange(code: code, redirectURI: redirectURI, attempt: attempt, configuration: configuration)
        if let refreshed = tokens.refresh_token {
            try keychain.save(refreshed)
            refreshToken = refreshed
            hasStoredSession = true
        } else if let existing = try keychain.load() {
            refreshToken = existing
            hasStoredSession = true
        } else {
            throw GoogleOAuthError.tokenExchangeFailed
        }
        accessToken = AccessToken(value: tokens.access_token, expiresAt: Date().addingTimeInterval(TimeInterval(tokens.expires_in)))
    }

    private func validAccessToken(using configuration: GoogleOAuthConfiguration) async throws -> String {
        if let accessToken, accessToken.expiresAt.timeIntervalSinceNow > 60 { return accessToken.value }
        return try await refreshAccessToken(using: configuration)
    }

    private func refreshAccessToken(using configuration: GoogleOAuthConfiguration) async throws -> String {
        let credential = try keychain.load() ?? refreshToken
        guard let credential else { throw GoogleOAuthError.authorizationDenied }
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            URLQueryItem(name: "client_id", value: configuration.clientID.rawValue),
            URLQueryItem(name: "client_secret", value: configuration.clientSecret),
            URLQueryItem(name: "refresh_token", value: credential),
            URLQueryItem(name: "grant_type", value: "refresh_token")
        ]
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw GoogleOAuthError.networkUnavailable
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            if (response as? HTTPURLResponse)?.statusCode == 400 || (response as? HTTPURLResponse)?.statusCode == 401 {
                try? keychain.delete()
                refreshToken = nil
                accessToken = nil
                isSignedIn = false
                hasStoredSession = false
                throw GoogleOAuthError.authorizationDenied
            }
            throw GoogleOAuthError.tokenEndpointRejected((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        let tokens = try JSONDecoder().decode(GoogleTokenResponse.self, from: data)
        if let replacement = tokens.refresh_token { try keychain.save(replacement); refreshToken = replacement }
        else { refreshToken = credential }
        let token = AccessToken(value: tokens.access_token, expiresAt: Date().addingTimeInterval(TimeInterval(tokens.expires_in)))
        accessToken = token
        return token.value
    }

    private func exchange(code: String, redirectURI: URL, attempt: OAuthAttempt, configuration: GoogleOAuthConfiguration) async throws -> GoogleTokenResponse {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            URLQueryItem(name: "client_id", value: configuration.clientID.rawValue),
            URLQueryItem(name: "client_secret", value: configuration.clientSecret),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: attempt.verifier),
            URLQueryItem(name: "redirect_uri", value: redirectURI.absoluteString),
            URLQueryItem(name: "grant_type", value: "authorization_code")
        ]
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw GoogleOAuthError.networkUnavailable
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw GoogleOAuthError.tokenEndpointRejected((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try JSONDecoder().decode(GoogleTokenResponse.self, from: data)
    }
}
