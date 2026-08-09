import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var menu: NSMenu?
    private var toggleItem: NSMenuItem?
    private var settingsController: SettingsWindowController?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            let image = NSImage(systemSymbolName: "circle.dashed", accessibilityDescription: "Echo")
            image?.isTemplate = true
            button.image = image
        }

        menu = NSMenu()
        toggleItem = NSMenuItem(title: "Dynamic Island Halo", action: #selector(toggleHalo), keyEquivalent: "")
        toggleItem?.target = self

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self

        let aboutItem = NSMenuItem(title: "About Echo", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self

        let quitItem = NSMenuItem(title: "Quit Echo", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self

        menu?.addItem(toggleItem!)
        menu?.addItem(NSMenuItem.separator())
        menu?.addItem(settingsItem)
        menu?.addItem(aboutItem)
        menu?.addItem(NSMenuItem.separator())
        menu?.addItem(quitItem)

        statusItem?.menu = menu
        menu?.delegate = self

        DynamicIslandController.shared.startIfEnabled()
    }

    func menuWillOpen(_ menu: NSMenu) {
        toggleItem?.state = DynamicIslandController.shared.running ? .on : .off
    }

    @objc private func toggleHalo() {
        if DynamicIslandController.shared.running {
            DynamicIslandController.shared.stop()
        } else {
            DynamicIslandController.shared.start()
        }
    }

    @objc private func showSettings() {
        if settingsController == nil {
            settingsController = SettingsWindowController()
        }
        NSApp.setActivationPolicy(.regular)
        settingsController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.modifierFlags.contains(.command) {
                switch event.charactersIgnoringModifiers {
                case "w":
                    self.closeSettings()
                    return nil
                case "h":
                    self.settingsController?.window?.miniaturize(nil)
                    return nil
                default:
                    return event
                }
            }
            return event
        }
    }

    private func closeSettings() {
        settingsController?.close()
        NSApp.setActivationPolicy(.accessory)
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitAction() {
        ToolHookManager.uninstallAllTools()
        NSApplication.shared.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        ToolHookManager.uninstallAllTools()
    }
}

final class SettingsWindowController: NSWindowController {
    convenience init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 520),
                             styleMask: [.titled, .closable, .miniaturizable],
                             backing: .buffered, defer: false)
        window.title = "Echo Settings"
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView())
        self.init(window: window)
    }
}
