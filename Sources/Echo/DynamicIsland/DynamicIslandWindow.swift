import AppKit

final class DynamicIslandWindow: NSPanel {
    static let windowSize = NSSize(width: 600, height: 600)

    var hotZoneProvider: (() -> NSRect?)?
    var onMouseMoved: (() -> Void)?
    private var mouseMonitor: Any?
    private var localMouseMonitor: Any?

    init() {
        super.init(contentRect: Self.preferredFrame(),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
    }

    override var canBecomeKey: Bool { !ignoresMouseEvents }
    override var canBecomeMain: Bool { false }

    static func preferredFrame() -> NSRect {
        let screen = DynamicIslandPreferences.targetScreen() ?? NSScreen.screens.first
        guard let screen else { return NSRect(origin: .zero, size: windowSize) }
        let f = screen.frame
        let notchCenterX: CGFloat
        if let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            notchCenterX = (l.maxX + r.minX) / 2
        } else {
            notchCenterX = f.midX
        }
        return NSRect(x: notchCenterX - windowSize.width / 2 - 1,
                      y: f.maxY - windowSize.height,
                      width: windowSize.width, height: windowSize.height)
    }

    func updateFrameForCurrentScreen() {
        setFrame(Self.preferredFrame(), display: true)
    }

    func startMousePassthrough() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.onMouseMoved?()
            self?.refreshIgnoreState()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.onMouseMoved?()
            self?.refreshIgnoreState()
            return event
        }
        refreshIgnoreState()
    }

    func stopMousePassthrough() {
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
        if let monitor = localMouseMonitor {
            NSEvent.removeMonitor(monitor)
            localMouseMonitor = nil
        }
    }

    func refreshIgnoreState() {
        guard let provider = hotZoneProvider else {
            ignoresMouseEvents = false
            return
        }
        if let zone = provider() {
            ignoresMouseEvents = !zone.contains(NSEvent.mouseLocation)
        } else {
            ignoresMouseEvents = false
        }
    }
}
