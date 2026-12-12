import AppKit
import SwiftUI

@MainActor
enum SettingsWindow {
    private final class WindowDelegate: NSObject, NSWindowDelegate {
        func windowWillClose(_ notification: Notification) {
            SettingsWindow.panel = nil
        }
    }

    private static let delegate = WindowDelegate()
    private static var panel: NSPanel?

    static func show() {
        if panel == nil {
            let screenHeight = NSScreen.main?.visibleFrame.height ?? 720
            let size = NSSize(width: 430, height: min(575, screenHeight - 48))
            // A nonactivating panel can take keyboard focus from a menu-bar
            // click without waiting for the accessory app to activate.
            let settingsPanel = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            settingsPanel.title = TaskPingLanguage.current().text("TaskPing Settings")
            settingsPanel.isReleasedWhenClosed = false
            settingsPanel.hidesOnDeactivate = false
            settingsPanel.collectionBehavior.insert(.moveToActiveSpace)
            settingsPanel.contentViewController = NSHostingController(rootView: TaskPingSettingsView())
            settingsPanel.setContentSize(size)
            settingsPanel.center()
            settingsPanel.delegate = delegate
            panel = settingsPanel
        }
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
    }
}
