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
            // A nonactivating panel can take keyboard focus from a menu-bar
            // click without waiting for the accessory app to activate.
            let settingsPanel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 430, height: 463),
                styleMask: [.titled, .closable, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            settingsPanel.title = "TaskPing Settings"
            settingsPanel.isReleasedWhenClosed = false
            settingsPanel.hidesOnDeactivate = false
            settingsPanel.collectionBehavior.insert(.moveToActiveSpace)
            settingsPanel.contentViewController = NSHostingController(rootView: TaskPingSettingsView())
            settingsPanel.setContentSize(NSSize(width: 430, height: 463))
            settingsPanel.center()
            settingsPanel.delegate = delegate
            panel = settingsPanel
        }
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
    }
}
