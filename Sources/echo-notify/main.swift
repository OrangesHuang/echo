import Foundation
import HookProtocol

let fm = FileManager.default
let stdinData = FileHandle.standardInput.readDataToEndOfFile()
guard !stdinData.isEmpty else { exit(0) }

if !fm.fileExists(atPath: HookProtocol.socketDir) {
    try? fm.createDirectory(atPath: HookProtocol.socketDir, withIntermediateDirectories: true)
}

let logPath = "\(HookProtocol.socketDir)/hook-events.jsonl"
let isoFormatter = ISO8601DateFormatter()
let logLine = "\(isoFormatter.string(from: Date()))\t\(String(data: stdinData, encoding: .utf8) ?? "<binary>")\n"

if let fh = FileHandle(forWritingAtPath: logPath) {
    fh.seekToEndOfFile()
    fh.write(Data(logLine.utf8))
    fh.closeFile()
} else {
    fm.createFile(atPath: logPath, contents: Data(logLine.utf8))
}

guard let obj = try? JSONSerialization.jsonObject(with: stdinData) as? [String: Any] else { exit(0) }

let source = ProcessInfo.processInfo.environment["ECHO_TOOL_SOURCE"]
let sessionId = obj["session_id"] as? String
let cwd = obj["cwd"] as? String
let toolName = obj["tool_name"] as? String
let toolUseId = obj["tool_use_id"] as? String
let model = obj["model"] as? String
let prompt = (obj["prompt"] as? String).map { String($0.prefix(80)) }
let agentId = obj["agent_id"] as? String
let transcriptPath = obj["transcript_path"] as? String
let error = obj["error"] as? String
let reason = obj["reason"] as? String
let durationMs = obj["duration_ms"] as? Int

var inputPreview: String?
if let toolInput = obj["tool_input"] as? [String: Any], let name = toolName {
    switch name {
    case "Read", "Edit", "Write", "NotebookEdit":
        inputPreview = (toolInput["file_path"] as? String).map { ($0 as NSString).lastPathComponent }
    case "Bash":
        inputPreview = (toolInput["command"] as? String).map { String($0.prefix(160)) }
    case "Glob", "Grep":
        inputPreview = (toolInput["pattern"] as? String).map { String($0.prefix(60)) }
    case "WebFetch":
        inputPreview = (toolInput["url"] as? String).map { String($0.prefix(60)) }
    case "WebSearch":
        inputPreview = (toolInput["query"] as? String).map { String($0.prefix(60)) }
    case "Agent":
        inputPreview = (toolInput["description"] as? String).map { String($0.prefix(60)) }
    default:
        for (_, v) in toolInput {
            if let s = v as? String, !s.isEmpty {
                inputPreview = String(s.prefix(60))
                break
            }
        }
    }
}

let notificationType: HookNotificationType
switch obj["hook_event_name"] as? String ?? "" {
case "SessionStart":       notificationType = .sessionStart
case "SessionEnd":         notificationType = .sessionEnd
case "UserPromptSubmit":   notificationType = .userPromptSubmit
case "PreToolUse":         notificationType = .preToolUse
case "PostToolUse":        notificationType = .postToolUse
case "PostToolUseFailure": notificationType = .postToolUseFailure
case "Stop":               notificationType = .stop
case "StopFailure":        notificationType = .stopFailure
case "SubagentStart":      notificationType = .subagentStart
case "SubagentStop":       notificationType = .subagentStop
case "PreCompact":         notificationType = .preCompact
case "CwdChanged":         notificationType = .cwdChanged
default:                   exit(0)
}

let notification = HookNotification(
    type: notificationType,
    source: source,
    sessionId: sessionId,
    cwd: cwd,
    toolName: toolName,
    toolUseId: toolUseId,
    model: model,
    reason: reason,
    durationMs: durationMs,
    error: error,
    prompt: prompt,
    agentId: agentId,
    inputPreview: inputPreview,
    transcriptPath: transcriptPath
)

guard let frame = try? HookFrame.encode(notification) else { exit(0) }

let fd = socket(AF_UNIX, SOCK_STREAM, 0)
guard fd >= 0 else { exit(0) }
defer { close(fd) }

var tv = timeval(tv_sec: 1, tv_usec: 0)
setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

var addr = sockaddr_un()
addr.sun_family = sa_family_t(AF_UNIX)
let pathBytes = Array(HookProtocol.socketPath.utf8)
guard pathBytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { exit(0) }
withUnsafeMutableBytes(of: &addr.sun_path) { dst in
    pathBytes.withUnsafeBufferPointer { src in
        _ = memcpy(dst.baseAddress, src.baseAddress, pathBytes.count)
    }
}

let ok = withUnsafePointer(to: &addr) { p in
    p.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
    }
}
guard ok == 0 else { exit(0) }

var sent = 0
frame.withUnsafeBytes { buf in
    let base = buf.baseAddress!
    while sent < frame.count {
        let n = send(fd, base.advanced(by: sent), frame.count - sent, 0)
        if n <= 0 { break }
        sent += n
    }
}
exit(0)
