import SwiftUI

private struct TaskRow: View {
    static let height: CGFloat = 48

    @Environment(\.taskPingLanguage) private var language
    let task: GoogleTasksPage.Item
    let mutation: TaskMutationState
    let complete: () -> Void
    let undo: () -> Void
    let showDetails: () -> Void

    var body: some View {
        let key = task.key
        let isComplete = mutation.canUndo(key)
        let isInFlight = mutation.isInFlight(key)
        let didFail = mutation.isFailed(key)
        let title = task.displayTitle(in: language)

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
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isComplete ? .secondary : .primary)
                    .lineLimit(2)
            }
            .toggleStyle(.checkbox)
            .disabled(isInFlight)
            .accessibilityHint(didFail ? language.text("Toggle again to retry the last change.") : "")

            Spacer(minLength: 0)

            if isInFlight {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(language.text("Updating task"))
            } else if didFail {
                Label(language.text("Retry"), systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Color(nsColor: .systemOrange))
            }

            if task.displayNotes != nil {
                Button(action: showDetails) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text("Show details for %@", title))
                .help(language.text("Show task details"))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: Self.height)
    }
}

struct ContentView: View {
    private struct TaskListSection {
        let title: String
        let tasks: [GoogleTasksPage.Item]
    }

    @ObservedObject var account: GoogleOAuthClient
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(TaskPingPreferences.pageSizeKey) private var pageSize = TaskPingPreferences.pageSizes.upperBound
    @AppStorage(TaskPingPreferences.themeKey) private var theme = TaskPingTheme.system
    @AppStorage(TaskPingLanguage.preferenceKey) private var language = TaskPingLanguage.english
    @State private var isExpanded = false
    @State private var selectedTaskKey: GoogleTaskKey?
    @State private var screenHeight: CGFloat?

    private var selectedTask: GoogleTasksPage.Item? {
        guard let selectedTaskKey else { return nil }
        return account.tasks.first { $0.key == selectedTaskKey } ?? account.mutation.undoRecords[selectedTaskKey]
    }

    private var visibleScreenHeight: CGFloat {
        screenHeight ?? NSScreen.main?.visibleFrame.height ?? 720
    }

    private var effectiveColorScheme: ColorScheme { theme.preferredColorScheme ?? colorScheme }
    private var palette: TaskPingTheme.Palette { theme.palette(for: colorScheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if account.isSignedIn {
                if let task = selectedTask, let notes = task.displayNotes {
                    taskDetails(title: task.displayTitle(in: language), notes: notes)
                } else {
                    taskContent
                }
            } else {
                signInContent
            }
        }
        .padding(17)
        .frame(width: 356, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .tint(palette.accent)
        .overlay(alignment: .topLeading) {
            ScreenHeightReader { screenHeight = $0 }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onDisappear {
            isExpanded = false
            selectedTaskKey = nil
        }
        .background {
            LinearGradient(
                colors: [palette.accent.opacity(effectiveColorScheme == .dark ? 0.14 : 0.08), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(palette.background)
        }
        .preferredColorScheme(theme.preferredColorScheme)
        // A menu-bar window can retain the system appearance after a theme switch.
        .environment(\.colorScheme, effectiveColorScheme)
        .environment(\.taskPingLanguage, language)
        .environment(\.locale, language.locale)
    }

    private func taskDetails(title: String, notes: String) -> some View {
        let content = VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: notes)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                selectedTaskKey = nil
            } label: {
                Label(language.text("Back to tasks"), systemImage: "chevron.left")
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)

            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                ScrollView { content }
            }
            .frame(maxHeight: min(360, max(100, visibleScreenHeight - 220)))
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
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
                            colors: [palette.iconTop, palette.iconBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(account.isSignedIn ? language.text("Todo") : "TaskPing")
                    .font(.system(size: 23, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)

                if account.isSignedIn {
                    Text(.now, format: .dateTime.weekday(.wide).month(.abbreviated).day().locale(language.locale))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                if account.isSignedIn {
                    iconAction(language.text("Refresh tasks"), symbol: "arrow.clockwise") {
                        Task { await account.refreshTasks() }
                    }
                    .disabled(account.isLoadingTasks)
                    .opacity(account.isLoadingTasks ? 0.45 : 1)
                }

                iconAction(language.text("Settings"), symbol: "gearshape") {
                    SettingsWindow.show()
                }

                iconAction(language.text("Quit TaskPing"), symbol: "power") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }

    @ViewBuilder
    private var taskContent: some View {
        let today = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        let sections = [
            TaskListSection(title: language.text("Open"), tasks: account.tasks.filter { $0.dueGroup(on: today) == .today }),
            TaskListSection(title: language.text("Overdue"), tasks: account.tasks.filter { $0.dueGroup(on: today) == .overdue }),
            TaskListSection(title: language.text("Completed"), tasks: account.undoableTasks)
        ].filter { !$0.tasks.isEmpty }

        if sections.isEmpty {
            HStack(spacing: 12) {
                if account.isLoadingTasks {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "tray")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(palette.accent)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                }
                Text(account.status.text(in: language))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(13)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        } else {
            taskList(sections: sections)

            switch account.status {
            case .upToDate: EmptyView()
            default:
                Text(account.status.text(in: language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func taskList(sections: [TaskListSection]) -> some View {
        let total = sections.reduce(0) { $0 + $1.tasks.count }
        let previewLimit = TaskPingPreferences.previewCount

        return VStack(spacing: 6) {
            if isExpanded && total > previewLimit {
                let pageSize = TaskPingPreferences.pageSize(pageSize)
                let screenLimit = max(80, visibleScreenHeight - 170)
                let sectionsInPage = visibleSections(sections, limit: pageSize).count
                let pageHeight = CGFloat(pageSize) * TaskRow.height
                    + CGFloat(pageSize - sectionsInPage)
                    + CGFloat(sectionsInPage) * 22
                    + CGFloat(sectionsInPage - 1) * 14
                let listHeight = total > pageSize ? min(screenLimit, pageHeight) : screenLimit
                ViewThatFits(in: .vertical) {
                    taskSections(sections, limit: total)
                        .fixedSize(horizontal: false, vertical: true)

                    ScrollViewReader { scroll in
                        ScrollView {
                            taskSections(sections, limit: total)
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
                taskSections(sections, limit: previewLimit)
            }

            if total > previewLimit {
                iconAction(
                    isExpanded
                        ? language.text("Show fewer tasks")
                        : language.text("Show %lld more tasks", total - previewLimit),
                    symbol: isExpanded ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill"
                ) {
                    isExpanded.toggle()
                }
            }
        }
    }

    private func visibleSections(
        _ sections: [TaskListSection], limit: Int
    ) -> [(section: TaskListSection, rows: ArraySlice<GoogleTasksPage.Item>)] {
        var remaining = limit
        return sections.compactMap { section in
            guard remaining > 0 else { return nil }
            let rows = section.tasks.prefix(remaining)
            remaining -= rows.count
            return (section, rows)
        }
    }

    private func taskSections(_ sections: [TaskListSection], limit: Int) -> some View {
        let visible = visibleSections(sections, limit: limit)
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(visible.indices, id: \.self) { index in
                let entry = visible[index]
                taskSection(entry.section.title, tasks: entry.rows, total: entry.section.tasks.count)
            }
        }
    }

    private func taskSection(
        _ title: String,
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
                    .accessibilityLabel(language.text(total == 1 ? "%lld task" : "%lld tasks", total))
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
                        undo: { Task { await account.undoCompletion(task) } },
                        showDetails: { selectedTaskKey = task.key }
                    )
                }
            }
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.primary.opacity(0.08))
                    .allowsHitTesting(false)
            }
        }
    }

    private var signInContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(account.status.text(in: language))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !account.hasStoredSession {
                Button {
                    Task { await account.signIn() }
                } label: {
                    Label(
                        language.text(account.isWaitingForBrowser ? "Reopen Google sign-in" : "Sign in with Google"),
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

    private func iconAction(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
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
