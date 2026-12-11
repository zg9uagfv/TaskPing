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

@MainActor
final class TaskPingLifecycle: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    let account = GoogleOAuthClient()
    private let defaults = UserDefaults.standard
    private let lastSlotKey = "lastReminderSlot"
    private var reminderLoop: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleIdentifier != nil {
            UNUserNotificationCenter.current().delegate = self
        }
        reminderLoop = Task { @MainActor [weak self] in
            await self?.account.restoreSession()
            while !Task.isCancelled {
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
        reminderLoop?.cancel()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    private func remindIfDue() async {
        guard account.isSignedIn, let slot = TaskPingReminders.slot(at: .now) else { return }
        let stamp = slot.timeIntervalSince1970
        guard defaults.double(forKey: lastSlotKey) != stamp,
              await account.refreshTasks() else { return }

        let count = account.tasks.count
        if count > 0 {
            let style = defaults.string(forKey: TaskPingPreferences.reminderStyleKey)
                .flatMap(ReminderStyle.init(rawValue:)) ?? .sound
            let message = count == 1 ? "1 task is due today." : "\(count) tasks are due today."
            _ = await TaskPingReminders.deliver(style: style, message: message)
        }
        defaults.set(stamp, forKey: lastSlotKey)
    }
}
