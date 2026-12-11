import SwiftUI

@main
struct TaskPingApp: App {
    @StateObject private var account = GoogleOAuthClient()

    var body: some Scene {
        MenuBarExtra("TaskPing", systemImage: "checklist") {
            ContentView(account: account)
                .onAppear { Task { await account.restoreSession() } }
        }
        .menuBarExtraStyle(.window)
    }
}
