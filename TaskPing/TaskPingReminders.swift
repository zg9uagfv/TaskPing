import AppKit
import UserNotifications

@MainActor
enum TaskPingReminders {
    private static let reminderSound = NSSound(named: "Glass")

    static let permissionMessage = "Allow TaskPing notifications in macOS System Settings to see pop-ups."

    static func popupPermission(requestIfNeeded: Bool) async -> Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if requestIfNeeded && settings.authorizationStatus == .notDetermined {
            return (try? await center.requestAuthorization(options: [.alert])) == true
        }
        return settings.alertSetting == .enabled
    }

    static func playSound() {
        reminderSound?.stop()
        if reminderSound?.play() != true {
            NSSound.beep()
        }
    }

    static func deliver(style: ReminderStyle, message: String) async -> String? {
        if style.playsSound {
            playSound()
        }
        guard style.showsPopup else { return nil }
        guard await popupPermission(requestIfNeeded: false) else { return permissionMessage }

        let content = UNMutableNotificationContent()
        content.title = "TaskPing"
        content.body = message
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    static func slot(at now: Date, calendar: Calendar = .current) -> Date? {
        let day = calendar.startOfDay(for: now)
        return [9, 20].reversed().compactMap { hour in
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
        }.first { start in
            start <= now && now.timeIntervalSince(start) < 15 * 60
        }
    }
}

struct TaskReminderSchedule {
    private struct Occurrence: Hashable {
        let task: GoogleTaskKey
        let minute: Int
    }

    private var currentDay: DateComponents?
    private var delivered: Set<Occurrence> = []

    mutating func dueTasks(
        _ tasks: [GoogleTasksPage.Item],
        at now: Date,
        includeFallback: Bool,
        calendar: Calendar = .current
    ) -> (tagged: [GoogleTasksPage.Item], fallback: [GoogleTasksPage.Item]) {
        let day = calendar.dateComponents([.year, .month, .day], from: now)
        if currentDay != day {
            currentDay = day
            delivered.removeAll()
        }

        let time = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        var tagged: [GoogleTasksPage.Item] = []
        var fallback: [GoogleTasksPage.Item] = []
        for task in tasks where task.dueGroup(on: day) == .today {
            if let minute = TaskTimeTag.first(in: task.title)?.minute ?? TaskTimeTag.first(in: task.notes)?.minute {
                if minute <= currentMinute, delivered.insert(Occurrence(task: task.key, minute: minute)).inserted {
                    tagged.append(task)
                }
            } else if includeFallback {
                fallback.append(task)
            }
        }
        return (tagged, fallback)
    }
}

@MainActor
final class TaskPingLifecycle: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    let account = GoogleOAuthClient()
    private let defaults = UserDefaults.standard
    private let lastSlotKey = "lastReminderSlot"
    private var reminderLoop: Task<Void, Never>?
    private var refresh: Task<Void, Never>?
    private var lastRefreshAttempt: Date?
    private var schedule = TaskReminderSchedule()
    private var dayChangeObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleIdentifier != nil {
            UNUserNotificationCenter.current().delegate = self
        }
        // Keep a visible menu current across the local midnight boundary even
        // while the app is idle; wake covers the day changing during sleep.
        // Expiry is local and never touches the network.
        if dayChangeObserver == nil {
            dayChangeObserver = NotificationCenter.default.addObserver(
                forName: .NSCalendarDayChanged, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.account.expireCompletedTasks()
                }
            }
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.account.expireCompletedTasks()
                }
            }
        }
        reminderLoop = Task { @MainActor [weak self] in
            await self?.account.restoreSession()
            self?.lastRefreshAttempt = .now
            while !Task.isCancelled {
                self?.account.expireCompletedTasks()
                self?.refreshTasksIfNeeded()
                await self?.remindIfDue()
                do {
                    try await Task.sleep(for: .seconds(30))
                } catch {
                    return
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let dayChangeObserver {
            NotificationCenter.default.removeObserver(dayChangeObserver)
            self.dayChangeObserver = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        reminderLoop?.cancel()
        refresh?.cancel()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    private func remindIfDue() async {
        guard account.isSignedIn else {
            schedule = TaskReminderSchedule()
            return
        }
        let now = Date.now
        let slot = TaskPingReminders.slot(at: now)?.timeIntervalSince1970
        let tasks = account.tasks.filter {
            !account.mutation.isInFlight($0.key) && !account.mutation.canUndo($0.key)
        }
        let due = schedule.dueTasks(tasks, at: now, includeFallback: slot != nil && slot != defaults.double(forKey: lastSlotKey))
        if let slot, !due.fallback.isEmpty {
            defaults.set(slot, forKey: lastSlotKey)
        }
        let reminders = due.tagged + due.fallback
        guard !reminders.isEmpty else { return }

        let style = defaults.string(forKey: TaskPingPreferences.reminderStyleKey)
            .flatMap(ReminderStyle.init(rawValue:)) ?? .sound
        let language = TaskPingLanguage.current(in: defaults)
        let message = reminders.map { $0.displayTitle(in: language) }.joined(separator: "\n")
        _ = await TaskPingReminders.deliver(style: style, message: message)
    }

    private func refreshTasksIfNeeded() {
        let now = Date.now
        guard account.isSignedIn, !account.isLoadingTasks, refresh == nil,
              lastRefreshAttempt.map({ now.timeIntervalSince($0) >= 60 || now < $0 }) ?? true else { return }
        lastRefreshAttempt = now
        refresh = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { refresh = nil }
            if await account.refreshTasks(), !Task.isCancelled {
                await remindIfDue()
            }
        }
    }
}
