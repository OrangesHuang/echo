import AppKit
import SwiftUI
import Combine

final class DynamicIslandController {
    static let shared = DynamicIslandController()

    private var window: DynamicIslandWindow?
    private var isHovering: Bool = false
    private var screenObserver: NSObjectProtocol?

    private init() {}

    var running: Bool { window != nil }

    func startIfEnabled() {
        if DynamicIslandPreferences.isEnabled {
            start()
        }
    }

    func start() {
        DispatchQueue.main.async {
            DynamicIslandPreferences.isEnabled = true
            self.showWindow()
            self.observeScreenChanges()
            HookBroker.shared.start()
            ToolHookManager.installHooksForEnabledTools()
        }
    }

    func stop() {
        DispatchQueue.main.async {
            DynamicIslandPreferences.isEnabled = false
            ToolHookManager.uninstallAllTools()
            HookBroker.shared.stop()
            self.window?.stopMousePassthrough()
            self.window?.orderOut(nil)
            self.window = nil
            self.isHovering = false
            IslandInteractionState.shared.isHovering = false
            if let obs = self.screenObserver {
                NotificationCenter.default.removeObserver(obs)
                self.screenObserver = nil
            }
        }
    }

    func refreshScreen() {
        window?.updateFrameForCurrentScreen()
        refreshHoverFromCursor()
    }

    private func showWindow() {
        if let w = window {
            w.orderFrontRegardless()
            return
        }
        let w = DynamicIslandWindow()
        let host = NSHostingView(rootView: DynamicIslandView())
        host.frame = NSRect(origin: .zero, size: DynamicIslandWindow.windowSize)
        w.contentView = host
        w.hotZoneProvider = { [weak self] in self?.computeHotZone() }
        w.onMouseMoved = { [weak self] in self?.refreshHoverFromCursor() }
        w.startMousePassthrough()
        refreshHoverFromCursor()
        w.orderFrontRegardless()
        window = w
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.window?.updateFrameForCurrentScreen()
            self?.refreshHoverFromCursor()
        }
    }

    private func computeHotZone() -> NSRect? {
        guard window != nil else { return nil }
        return isHovering ? hoverPillHotZone() : .zero
    }

    private func hoverDetectionZone() -> NSRect {
        guard let screen = DynamicIslandPreferences.targetScreen() else { return .zero }
        let f = screen.frame
        let notchCenterX: CGFloat
        if let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            notchCenterX = (l.maxX + r.minX) / 2
        } else {
            notchCenterX = f.midX
        }
        let n = NotchGeometry.from(screen: screen)

        if isHovering {
            let w = n.width + 280
            let rows = CGFloat(max(min(SessionStore.shared.activeSessions.count, 6), 1))
            let h = (n.height + 2) + rows * 82 + 40
            return NSRect(x: notchCenterX - w / 2, y: f.maxY - h, width: w, height: h)
        } else {
            let w = n.width + 20
            let h = n.height + 4
            return NSRect(x: notchCenterX - w / 2, y: f.maxY - h, width: w, height: h)
        }
    }

    private func hoverPillHotZone() -> NSRect {
        let sessions = SessionStore.shared.activeSessions
        guard !sessions.isEmpty, let screen = DynamicIslandPreferences.targetScreen() else { return .zero }
        let f = screen.frame
        let notchCenterX: CGFloat
        if let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            notchCenterX = (l.maxX + r.minX) / 2
        } else {
            notchCenterX = f.midX
        }
        let n = NotchGeometry.from(screen: screen)
        let w = n.width + 260
        let rows = CGFloat(min(sessions.count, 6))
        let h = (n.height + 2) + rows * 82 + 12
        return NSRect(x: notchCenterX - w / 2, y: f.maxY - h, width: w, height: h)
    }

    private func refreshHoverFromCursor() {
        let nowHovering = hoverDetectionZone().contains(NSEvent.mouseLocation)
        if nowHovering != isHovering {
            isHovering = nowHovering
            IslandInteractionState.shared.isHovering = nowHovering
            window?.refreshIgnoreState()
            if nowHovering {
                window?.makeKey()
            }
        }
    }
}
