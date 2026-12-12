import ServiceManagement
import SwiftUI

enum TaskPingPreferences {
    static let pageSizeKey = "taskListPageSize"
    static let reminderStyleKey = "reminderStyle"
    static let themeKey = "appearanceTheme"
    static let previewCount = 5
    static let pageSizes = previewCount...20

    static func pageSize(_ value: Int) -> Int {
        min(max(value, pageSizes.lowerBound), pageSizes.upperBound)
    }

    static func typedPageSize(_ input: String) -> Int? {
        let digits = input.compactMap(\.wholeNumberValue).filter { (0...9).contains($0) }
        guard !digits.isEmpty else { return nil }
        return digits.reduce(0) { min($0 * 10 + $1, pageSizes.upperBound) }
    }
}

enum ReminderStyle: String, CaseIterable, Identifiable {
    case sound
    case popup
    case combined

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .sound: "Sound"
        case .popup: "Pop-up"
        case .combined: "Sound and pop-up"
        }
    }

    var playsSound: Bool { self != .popup }
    var showsPopup: Bool { self != .sound }
}

struct TaskPingSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(TaskPingPreferences.pageSizeKey) private var pageSize = TaskPingPreferences.pageSizes.upperBound
    @AppStorage(TaskPingPreferences.reminderStyleKey) private var reminderStyle = ReminderStyle.sound
    @AppStorage(TaskPingPreferences.themeKey) private var theme = TaskPingTheme.system
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var reminderError: String?
    @State private var showsReminderPreview = false
    @State private var playedSoundPreview = false
    @State private var pageSizeInput = ""
    @FocusState private var isEditingPageSize: Bool

    var body: some View {
        let palette = theme.palette(for: colorScheme)
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $theme) {
                    ForEach(TaskPingTheme.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
            }

            Section("Startup") {
                Toggle("Launch at login", isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setLaunchAtLogin
                ))
                if loginStatus == .requiresApproval {
                    Text("Allow TaskPing in macOS Login Items.")
                        .foregroundStyle(.secondary)
                    Button("Open Login Items") {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let loginError {
                    Text(loginError)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Reminders") {
                Picker("Reminder style", selection: $reminderStyle) {
                    ForEach(ReminderStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .onChange(of: reminderStyle) { _, style in
                    reminderError = nil
                    playedSoundPreview = false
                    if style.showsPopup {
                        Task { await requestPopupPermission() }
                    }
                }

                Text("Add a time like 09:30 to a task’s title or notes. Tasks without a time use 09:00 and 20:00.")
                    .foregroundStyle(.secondary)

                Button("Test reminder", action: previewReminder)

                if playedSoundPreview {
                    Text("Test sound played. Check your Mac volume if you did not hear it.")
                        .foregroundStyle(.secondary)
                }

                if let reminderError {
                    Text(reminderError)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Task list") {
                LabeledContent("Tasks in expanded view") {
                    TextField("Tasks in expanded view", text: $pageSizeInput)
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 62)
                        .focused($isEditingPageSize)
                        .onChange(of: pageSizeInput) { _, input in
                            let normalized = TaskPingPreferences.typedPageSize(input).map { String($0) } ?? ""
                            if normalized != input { pageSizeInput = normalized }
                        }
                        .onSubmit(commitPageSize)
                }
                Text("Enter 5–20. The expanded list also fits the available screen height.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .frame(width: 430)
        .tint(palette.accent)
        .background(palette.background)
        .background {
            SettingsWindowControls(colorScheme: theme.preferredColorScheme)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .preferredColorScheme(theme.preferredColorScheme)
        .alert("TaskPing reminder", isPresented: $showsReminderPreview) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This is a reminder preview.")
        }
        .onAppear {
            loginStatus = SMAppService.mainApp.status
            pageSizeInput = String(TaskPingPreferences.pageSize(pageSize))
        }
        .onChange(of: isEditingPageSize) { _, isEditing in
            if !isEditing { commitPageSize() }
        }
        .onDisappear { commitPageSize() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    private func previewReminder() {
        if reminderStyle.playsSound {
            TaskPingReminders.playSound()
        }
        playedSoundPreview = reminderStyle == .sound
        showsReminderPreview = reminderStyle.showsPopup
    }

    private func commitPageSize() {
        let entered = TaskPingPreferences.typedPageSize(pageSizeInput)
        pageSize = TaskPingPreferences.pageSize(entered ?? pageSize)
        pageSizeInput = String(pageSize)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        loginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }

    private func requestPopupPermission() async {
        let allowed = await TaskPingReminders.popupPermission(requestIfNeeded: true)
        guard reminderStyle.showsPopup else { return }
        reminderError = allowed ? nil : TaskPingReminders.permissionMessage
    }
}

private struct SettingsWindowControls: NSViewRepresentable {
    let colorScheme: ColorScheme?

    func makeNSView(context: Context) -> TitleBarView { TitleBarView() }

    func updateNSView(_ view: TitleBarView, context: Context) {
        view.appearanceName = colorScheme.map { $0 == .dark ? .darkAqua : .aqua }
    }

    final class TitleBarView: NSView {
        var appearanceName: NSAppearance.Name? {
            didSet { updateAppearance() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window?.standardWindowButton(.zoomButton)?.isHidden = true
            updateAppearance()
        }

        private func updateAppearance() {
            guard let window, window.appearance?.name != appearanceName else { return }
            window.appearance = appearanceName.flatMap { NSAppearance(named: $0) }
        }
    }
}
