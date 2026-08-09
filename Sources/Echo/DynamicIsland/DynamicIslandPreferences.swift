import Foundation
import AppKit

enum DynamicIslandPreferences {
    private static let enabledKey = "DynamicIsland.enabled"
    private static let selectedScreenIDKey = "DynamicIsland.selectedScreenID"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var selectedScreenID: String? {
        get {
            let val = UserDefaults.standard.string(forKey: selectedScreenIDKey) ?? ""
            return val.isEmpty ? nil : val
        }
        set { UserDefaults.standard.set(newValue ?? "", forKey: selectedScreenIDKey) }
    }

    static func targetScreen() -> NSScreen? {
        if let id = selectedScreenID,
           let s = NSScreen.screens.first(where: { $0.stableID == id }) {
            return s
        }
        return NSScreen.main ?? NSScreen.screens.first
    }
}

extension NSScreen {
    var stableID: String {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue
            ?? UUID().uuidString
    }

    var displayName: String {
        (value(forKey: "localizedName") as? String) ?? "Display \(stableID)"
    }

    var resolutionString: String {
        "\(Int(frame.width))\u{00D7}\(Int(frame.height)) @ \(Int(backingScaleFactor))\u{00D7}"
    }
}
