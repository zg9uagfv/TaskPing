import SwiftUI

@main
struct TaskPingApp: App {
    @NSApplicationDelegateAdaptor(TaskPingLifecycle.self) private var lifecycle

    var body: some Scene {
        MenuBarExtra("TaskPing", systemImage: "checklist") {
            ContentView(account: lifecycle.account)
        }
        .menuBarExtraStyle(.window)

        Settings {
            TaskPingSettingsView()
        }
        .windowResizability(.contentSize)
    }
}
