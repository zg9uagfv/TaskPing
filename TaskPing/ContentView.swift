import SwiftUI

private struct TaskRow: View {
    static let height: CGFloat = 48

    let task: GoogleTasksPage.Item
    let mutation: TaskMutationState
    let complete: () -> Void
    let undo: () -> Void

    var body: some View {
        let key = task.key
        let isComplete = mutation.canUndo(key)
        let isInFlight = mutation.isInFlight(key)
        let didFail = mutation.isFailed(key)

        HStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { isComplete },
                set: { isChecked in
                    if isChecked {
                        complete()
                    } else {
                        undo()
                    }
                }
            )) {
                Text(task.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isComplete ? .secondary : .primary)
                    .lineLimit(2)
            }
            .toggleStyle(.checkbox)
            .disabled(isInFlight)
            .accessibilityHint(didFail ? "Toggle again to retry the last change." : "")

            Spacer(minLength: 0)

            if isInFlight {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Updating task")
            } else if didFail {
                Label("Retry", systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Color(nsColor: .systemOrange))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: Self.height)
    }
}

struct ContentView: View {
    @ObservedObject var account: GoogleOAuthClient
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openSettings) private var openSettings
    @AppStorage(TaskPingPreferences.pageSizeKey) private var pageSize = TaskPingPreferences.pageSizes.upperBound
    @State private var isExpanded = false
    @State private var screenHeight: CGFloat?

    private var visibleScreenHeight: CGFloat {
        screenHeight ?? NSScreen.main?.visibleFrame.height ?? 720
    }

    private var accent: Color {
        colorScheme == .dark
            ? Color(red: 0.43, green: 0.64, blue: 1)
            : Color(red: 0.21, green: 0.34, blue: 0.79)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if account.isSignedIn {
                taskContent
            } else {
                signInContent
            }
        }
        .padding(17)
        .frame(width: 356, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .tint(accent)
        .overlay(alignment: .topLeading) {
            ScreenHeightReader { screenHeight = $0 }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onDisappear { isExpanded = false }
        .background {
            LinearGradient(
                colors: [accent.opacity(colorScheme == .dark ? 0.14 : 0.08), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "checklist")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 43, height: 43)
                .background {
                    RoundedRectangle(cornerRadius: 13)
                        .fill(LinearGradient(
                            colors: [
                                Color(red: 0.34, green: 0.48, blue: 0.91),
                                Color(red: 0.20, green: 0.31, blue: 0.74)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(account.isSignedIn ? "Todo" : "TaskPing")
                    .font(.system(size: 23, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)

                if account.isSignedIn {
                    Text(.now, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                if account.isSignedIn {
                    iconAction("Refresh tasks", symbol: "arrow.clockwise") {
                        Task { await account.refreshTasks() }
                    }
                    .disabled(account.isLoadingTasks)
                    .opacity(account.isLoadingTasks ? 0.45 : 1)
                }

                iconAction("Settings", symbol: "gearshape") {
                    NSApplication.shared.activate()
                    openSettings()
                }

                iconAction("Quit TaskPing", symbol: "power") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }

    @ViewBuilder
    private var taskContent: some View {
        let completed = account.undoableTasks

        if account.tasks.isEmpty && completed.isEmpty {
            HStack(spacing: 12) {
                if account.isLoadingTasks {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "tray")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                }
                Text(account.status)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(13)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        } else {
            taskList(completed: completed)

            if account.status != "Today's tasks" {
                Text(account.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func taskList(completed: [GoogleTasksPage.Item]) -> some View {
        let tasks = account.tasks
        let total = tasks.count + completed.count
        let previewLimit = TaskPingPreferences.previewCount
        let previewTasks = tasks.prefix(previewLimit)
        let previewCompleted = completed.prefix(previewLimit - previewTasks.count)

        return VStack(spacing: 6) {
            if isExpanded && total > previewLimit {
                let pageSize = TaskPingPreferences.pageSize(pageSize)
                let screenLimit = max(80, visibleScreenHeight - 170)
                let sectionsInPage = tasks.isEmpty || tasks.count >= pageSize ? 1 : 2
                let pageHeight = CGFloat(pageSize) * TaskRow.height
                    + CGFloat(pageSize - sectionsInPage)
                    + CGFloat(sectionsInPage) * 22
                    + (sectionsInPage == 2 ? 14 : 0)
                let listHeight = total > pageSize ? min(screenLimit, pageHeight) : screenLimit
                ViewThatFits(in: .vertical) {
                    taskSections(tasks: tasks[...], completed: completed[...])
                        .fixedSize(horizontal: false, vertical: true)

                    ScrollViewReader { scroll in
                        ScrollView {
                            taskSections(tasks: tasks[...], completed: completed[...])
                                .id("taskListTop")
                        }
                        .onAppear {
                            DispatchQueue.main.async {
                                scroll.scrollTo("taskListTop", anchor: .top)
                            }
                        }
                    }
                    .frame(height: listHeight)
                }
                .frame(maxHeight: listHeight)
            } else {
                taskSections(tasks: previewTasks, completed: previewCompleted)
            }

            if total > previewLimit {
                iconAction(
                    isExpanded ? "Show fewer tasks" : "Show \(total - previewLimit) more tasks",
                    symbol: isExpanded ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill"
                ) {
                    isExpanded.toggle()
                }
            }
        }
    }

    private func taskSections(
        tasks: ArraySlice<GoogleTasksPage.Item>,
        completed: ArraySlice<GoogleTasksPage.Item>
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !tasks.isEmpty {
                taskSection("Open", tasks: tasks, total: account.tasks.count)
            }
            if !completed.isEmpty {
                taskSection("Completed", tasks: completed, total: account.mutation.undoRecords.count)
            }
        }
    }

    private func taskSection(
        _ title: LocalizedStringKey,
        tasks: ArraySlice<GoogleTasksPage.Item>,
        total: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                Text(total, format: .number)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("\(total) tasks"))
            }
            .padding(.horizontal, 3)

            VStack(spacing: 0) {
                ForEach(tasks, id: \.key) { task in
                    if task.key != tasks.first?.key {
                        Divider()
                            .padding(.horizontal, 12)
                    }
                    TaskRow(
                        task: task,
                        mutation: account.mutation,
                        complete: { Task { await account.completeTask(task) } },
                        undo: { Task { await account.undoCompletion(task) } }
                    )
                }
            }
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.primary.opacity(0.08))
                    .allowsHitTesting(false)
            }
        }
    }

    private var signInContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(account.status)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !account.hasStoredSession {
                Button {
                    Task { await account.signIn() }
                } label: {
                    Label(
                        account.isWaitingForBrowser ? "Reopen Google sign-in" : "Sign in with Google",
                        systemImage: "arrow.up.right.square"
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .disabled(account.isLoadingTasks && !account.isWaitingForBrowser)
            }
        }
    }

    private func iconAction(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .help(Text(title))
    }
}

private struct ScreenHeightReader: NSViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> ScreenView {
        ScreenView(onChange: onChange)
    }

    func updateNSView(_ view: ScreenView, context: Context) {
        view.onChange = onChange
    }

    final class ScreenView: NSView {
        var onChange: (CGFloat) -> Void
        private var lastHeight: CGFloat?

        init(onChange: @escaping (CGFloat) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)

            let notifications = NotificationCenter.default
            notifications.addObserver(
                self, selector: #selector(screenChanged(_:)),
                name: NSWindow.didChangeScreenNotification, object: nil
            )
            notifications.addObserver(
                self, selector: #selector(screenParametersChanged(_:)),
                name: NSApplication.didChangeScreenParametersNotification, object: nil
            )
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            reportHeight()
        }

        @objc private func screenChanged(_ notification: Notification) {
            guard let changedWindow = notification.object as? NSWindow, changedWindow === window else { return }
            reportHeight()
        }

        @objc private func screenParametersChanged(_ notification: Notification) {
            reportHeight()
        }

        private func reportHeight() {
            guard let height = window?.screen?.visibleFrame.height, height != lastHeight else { return }
            lastHeight = height
            DispatchQueue.main.async { [weak self] in self?.onChange(height) }
        }
    }
}
