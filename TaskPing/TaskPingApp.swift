import SwiftUI

@main
struct TaskPingApp: App {
    var body: some Scene {
        MenuBarExtra("TaskPing", systemImage: "checklist") {
            ContentView()
        }
        .menuBarExtraStyle(.window)
    }
}
