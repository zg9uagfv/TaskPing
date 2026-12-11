import SwiftUI

struct ContentView: View {
    @StateObject private var account = GoogleOAuthClient()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TaskPing")
                .font(.headline)
            Text(account.status)
                .foregroundStyle(.secondary)
            if account.isSignedIn {
                if account.tasks.isEmpty {
                    Text("No tasks due today")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(account.tasks) { task in
                        Text(task.displayTitle)
                            .lineLimit(2)
                    }
                }
                Button("Refresh tasks") {
                    Task { await account.refreshTasks() }
                }
            }
            if account.hasStoredSession && account.tasks.isEmpty {
                Button("Load today's tasks") {
                    Task { await account.restoreSession() }
                }
            }
            if !account.isSignedIn && !account.hasStoredSession {
                Button("Sign in with Google") {
                    Task { await account.signIn() }
                }
            }
            Button("Quit TaskPing") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
    }
}
