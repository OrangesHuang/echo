import Foundation

struct TerminalTool {
    let id: String
    let displayName: String
    let settingsPath: String
    let enabledDefaultsKey: String

    var resolvedSettingsPath: String {
        NSString(string: settingsPath).expandingTildeInPath
    }
}

final class ToolHookManager {
    static let shared = ToolHookManager()

    private static let sourceEnvVar = "ECHO_TOOL_SOURCE"
    private static let ownedBasename = "echo-notify"

    private static let notifyEvents: [String] = [
        "SessionStart", "SessionEnd",
        "UserPromptSubmit",
        "PreToolUse", "PostToolUse", "PostToolUseFailure",
        "Stop", "StopFailure",
        "SubagentStart", "SubagentStop",
        "PreCompact", "CwdChanged",
    ]

    static let tools: [TerminalTool] = [
        TerminalTool(id: "qoder",
                     displayName: "Qoder CLI CN",
                     settingsPath: "~/.qoder-cn/settings.json",
                     enabledDefaultsKey: "Echo.hook.qoder.enabled"),
        TerminalTool(id: "qoder-intl",
                     displayName: "Qoder CLI",
                     settingsPath: "~/.qoder/settings.json",
                     enabledDefaultsKey: "Echo.hook.qoder-intl.enabled")
    ]

    static func isEnabled(_ tool: TerminalTool) -> Bool {
        UserDefaults.standard.object(forKey: tool.enabledDefaultsKey) == nil
            ? true
            : UserDefaults.standard.bool(forKey: tool.enabledDefaultsKey)
    }

    static func setEnabled(_ tool: TerminalTool, _ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: tool.enabledDefaultsKey)
        enabled ? installHooks(for: tool) : uninstallHooks(for: tool)
    }

    static func installHooksForEnabledTools() {
        for tool in tools {
            if isEnabled(tool) {
                installHooks(for: tool)
            }
        }
    }

    static func uninstallAllTools() {
        for tool in tools {
            uninstallHooks(for: tool)
        }
    }

    // MARK: - Install

    static func installHooks(for tool: TerminalTool) {
        let path = tool.resolvedSettingsPath
        let command = expectedCommand(for: tool)

        if installedCommandMatchesCurrent(for: tool) { return }

        var json: [String: Any] = loadJSON(at: path) ?? [:]
        var hooks = json["hooks"] as? [String: Any] ?? [:]

        for event in notifyEvents {
            var entries = hooks[event] as? [[String: Any]] ?? []
            entries.removeAll { entry in
                guard let hookList = entry["hooks"] as? [[String: Any]] else { return false }
                return hookList.contains { isOwned($0["command"] as? String) }
            }
            entries.append([
                "hooks": [[
                    "command": command,
                    "timeout": 3,
                    "type": "command",
                    "async": true
                ] as [String: Any]]
            ])
            hooks[event] = entries
        }

        json["hooks"] = hooks
        saveJSON(json, to: path)
    }

    // MARK: - Uninstall

    static func uninstallHooks(for tool: TerminalTool) {
        let path = tool.resolvedSettingsPath
        guard hooksInstalled(for: tool) else { return }
        guard var json: [String: Any] = loadJSON(at: path),
              var hooks = json["hooks"] as? [String: Any] else { return }

        for event in notifyEvents {
            guard var entries = hooks[event] as? [[String: Any]] else { continue }
            entries.removeAll { entry in
                guard let hookList = entry["hooks"] as? [[String: Any]] else { return false }
                return hookList.contains { isOwnedByTool($0, tool: tool) }
            }
            if entries.isEmpty { hooks.removeValue(forKey: event) } else { hooks[event] = entries }
        }
        if hooks.isEmpty { json.removeValue(forKey: "hooks") } else { json["hooks"] = hooks }
        saveJSON(json, to: path)
    }

    // MARK: - Status

    static func hooksInstalled(for tool: TerminalTool) -> Bool {
        guard let data = FileManager.default.contents(atPath: tool.resolvedSettingsPath),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else { return false }
        let installed = notifyEvents.filter { event in
            guard let entries = hooks[event] as? [[String: Any]] else { return false }
            return entries.contains { entry in
                guard let list = entry["hooks"] as? [[String: Any]] else { return false }
                return list.contains { isOwnedByTool($0, tool: tool) }
            }
        }
        return installed.count >= notifyEvents.count
    }

    // MARK: - Internal

    private static func expectedCommand(for tool: TerminalTool) -> String {
        ensureWrapperExists(for: tool)
        return wrapperPath(for: tool)
    }

    private static func installedCommandMatchesCurrent(for tool: TerminalTool) -> Bool {
        let path = tool.resolvedSettingsPath
        let command = expectedCommand(for: tool)
        guard let data = FileManager.default.contents(atPath: path),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else { return false }

        for event in notifyEvents {
            guard let entries = hooks[event] as? [[String: Any]] else { return false }
            let hasMatch = entries.contains { entry in
                guard let list = entry["hooks"] as? [[String: Any]] else { return false }
                return list.contains { ($0["command"] as? String) == command }
            }
            if !hasMatch { return false }
        }
        return true
    }

    // MARK: - Ownership

    private static func isOwned(_ command: String?) -> Bool {
        guard let cmd = command else { return false }
        let stripped = cmd.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        let basename = (stripped as NSString).lastPathComponent
        return basename == ownedBasename
            || (basename.hasPrefix("echo-notify-") && basename.hasSuffix(".sh"))
    }

    private static func isOwnedByTool(_ hook: [String: Any], tool: TerminalTool) -> Bool {
        guard let cmd = hook["command"] as? String else { return false }
        if cmd == expectedCommand(for: tool) { return true }
        guard isOwned(cmd) else { return false }
        return cmd.contains("\(sourceEnvVar)=\(tool.id)")
    }

    // MARK: - Wrapper

    private static func wrapperDirectory() -> String {
        let dir = NSString(string: "~/.echo/hooks").expandingTildeInPath
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func wrapperPath(for tool: TerminalTool) -> String {
        "\(wrapperDirectory())/echo-notify-\(tool.id).sh"
    }

    private static var rawNotifyBinaryPath: String {
        if let bundlePath = Bundle.main.executablePath {
            let dir = (bundlePath as NSString).deletingLastPathComponent
            return (dir as NSString).appendingPathComponent(ownedBasename)
        }
        return "/usr/local/bin/\(ownedBasename)"
    }

    private static func ensureWrapperExists(for tool: TerminalTool) {
        let path = wrapperPath(for: tool)
        let script = """
        #!/bin/bash
        export \(sourceEnvVar)=\(tool.id)
        exec "\(rawNotifyBinaryPath)"
        """
        let data = Data(script.utf8)
        if let existing = FileManager.default.contents(atPath: path), existing == data { return }
        let tmp = path + ".tmp"
        FileManager.default.createFile(atPath: tmp, contents: data)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmp)
        try? FileManager.default.removeItem(atPath: path)
        try? FileManager.default.moveItem(atPath: tmp, toPath: path)
    }

    // MARK: - JSON I/O

    private static func loadJSON(at path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private static func saveJSON(_ json: [String: Any], to path: String) {
        let dir = (path as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let opts: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? JSONSerialization.data(withJSONObject: json, options: opts) else { return }
        if let existing = FileManager.default.contents(atPath: path), existing == data { return }

        let tmp = path + ".tmp"
        FileManager.default.createFile(atPath: tmp, contents: data)
        try? FileManager.default.removeItem(atPath: path)
        try? FileManager.default.moveItem(atPath: tmp, toPath: path)
    }
}
