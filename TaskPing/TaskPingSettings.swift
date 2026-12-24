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

enum TaskPingAppVersion {
    static func displayString(
        from infoDictionary: [String: Any]? = Bundle.main.infoDictionary,
        language: TaskPingLanguage = .english
    ) -> String {
        let shortVersion = trimmedString(infoDictionary?["CFBundleShortVersionString"])
        let buildVersion = trimmedString(infoDictionary?["CFBundleVersion"])

        switch (shortVersion, buildVersion) {
        case let (short?, build?):
            return "\(short) (\(build))"
        case let (short?, nil):
            return short
        case let (nil, build?):
            return build
        case (nil, nil):
            return language.text("Unknown")
        }
    }

    private static func trimmedString(_ value: Any?) -> String? {
        guard let text = value as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

enum ReminderStyle: String, CaseIterable, Identifiable {
    case sound
    case popup
    case combined

    var id: Self { self }

    var title: String {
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
    @AppStorage(TaskPingLanguage.preferenceKey) private var language = TaskPingLanguage.english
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
            Section(language.text("Appearance")) {
                Picker(language.text("Language"), selection: $language) {
                    ForEach(TaskPingLanguage.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                Picker(language.text("Theme"), selection: $theme) {
                    ForEach(TaskPingTheme.allCases) { option in
                        Text(language.text(option.title)).tag(option)
                    }
                }
            }

            Section(language.text("Startup")) {
                Toggle(language.text("Launch at login"), isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setLaunchAtLogin
                ))
                if loginStatus == .requiresApproval {
                    Text(language.text("Allow TaskPing in macOS Login Items."))
                        .foregroundStyle(.secondary)
                    Button(language.text("Open Login Items")) {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let loginError {
                    Text(loginError)
                        .foregroundStyle(.secondary)
                }
            }

            Section(language.text("Reminders")) {
                Picker(language.text("Reminder style"), selection: $reminderStyle) {
                    ForEach(ReminderStyle.allCases) { style in
                        Text(language.text(style.title)).tag(style)
                    }
                }
                .onChange(of: reminderStyle) { _, style in
                    reminderError = nil
                    playedSoundPreview = false
                    if style.showsPopup {
                        Task { await requestPopupPermission() }
                    }
                }

                Text(language.text("Add a time like 09:30 to a task’s title or notes. Tasks without a time use 09:00 and 20:00."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button(language.text("Test reminder"), action: previewReminder)

                if playedSoundPreview {
                    Text(language.text("Test sound played. Check your Mac volume if you did not hear it."))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let reminderError {
                    Text(language.text(reminderError))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section(language.text("Task list")) {
                LabeledContent(language.text("Tasks in expanded view")) {
                    TextField(language.text("Tasks in expanded view"), text: $pageSizeInput)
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
                Text(language.text("Enter 5–20. The expanded list also fits the available screen height."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section(language.text("About")) {
                LabeledContent(language.text("Version")) {
                    Text(TaskPingAppVersion.displayString(language: language))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .frame(width: 430)
        .tint(palette.accent)
        .background(palette.background)
        .background {
            SettingsWindowControls(title: language.text("TaskPing Settings"), colorScheme: theme.preferredColorScheme)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .preferredColorScheme(theme.preferredColorScheme)
        .environment(\.locale, language.locale)
        .alert(language.text("TaskPing reminder"), isPresented: $showsReminderPreview) {
            Button(language.text("OK"), role: .cancel) {}
        } message: {
            Text(language.text("This is a reminder preview."))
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
    let title: String
    let colorScheme: ColorScheme?

    func makeNSView(context: Context) -> TitleBarView {
        let view = TitleBarView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: TitleBarView, context: Context) {
        view.windowTitle = title
        view.appearanceName = colorScheme.map { $0 == .dark ? .darkAqua : .aqua }
    }

    final class TitleBarView: NSView {
        var windowTitle = "" {
            didSet { window?.title = windowTitle }
        }

        var appearanceName: NSAppearance.Name? {
            didSet { updateAppearance() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.title = windowTitle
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
