import SwiftUI

private struct TaskRow: View {
    let task: GoogleTasksPage.Item
    let mutation: TaskMutationState
    let complete: () -> Void
    let undo: () -> Void

    var body: some View {
        let key = task.key
        let isInFlight = mutation.isInFlight(key)
        let didFail = mutation.isFailed(key)

        HStack(alignment: .firstTextBaseline) {
            Toggle(isOn: Binding(
                get: { mutation.canUndo(key) },
                set: { isChecked in
                    if isChecked {
                        complete()
                    } else {
                        undo()
                    }
                }
            )) {
                Text(task.displayTitle)
                    .lineLimit(2)
            }
            .toggleStyle(.checkbox)
            .disabled(isInFlight)
            .accessibilityHint(didFail ? "Toggle again to retry the last change." : "")

            Spacer(minLength: 4)
            if isInFlight {
                ProgressView()
                    .controlSize(.small)
            } else if didFail {
                Text("Retry")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ContentView: View {
    @ObservedObject var account: GoogleOAuthClient

    private func row(for task: GoogleTasksPage.Item) -> TaskRow {
        TaskRow(
            task: task,
            mutation: account.mutation,
            complete: { Task { await account.completeTask(task) } },
            undo: { Task { await account.undoCompletion(task) } }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TaskPing")
                .font(.headline)
            Text(account.status)
                .foregroundStyle(.secondary)
            if account.isSignedIn {
                if !account.tasks.isEmpty {
                    ForEach(account.tasks, id: \.key) { task in
                        row(for: task)
                    }
                }
                if !account.undoableTasks.isEmpty {
                    Text("Completed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(account.undoableTasks, id: \.key) { task in
                        row(for: task)
                    }
                }
                Button("Refresh tasks") {
                    Task { await account.refreshTasks() }
                }
                .disabled(account.isLoadingTasks)
            }
            if !account.isSignedIn && !account.hasStoredSession {
                Button(account.isWaitingForBrowser ? "Reopen Google sign-in" : "Sign in with Google") {
                    Task { await account.signIn() }
                }
                .disabled(account.isLoadingTasks && !account.isWaitingForBrowser)
            }
            Button("Quit TaskPing") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
    }
}
