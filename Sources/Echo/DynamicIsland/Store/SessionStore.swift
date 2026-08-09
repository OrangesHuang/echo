import Foundation
import Combine
import HookProtocol

final class SessionStore: ObservableObject {
    static let shared = SessionStore()

    @Published private(set) var sessions: [String: Session] = [:]
    @Published private(set) var now: Date = Date()

    private var heartbeat: DispatchSourceTimer?

    static let idleFlashThreshold: TimeInterval = 30
    static let toolStaleWindow: TimeInterval = 30
    static let sessionStaleWindow: TimeInterval = 300

    private init() {
        startHeartbeat()
    }

    var activeSessions: [Session] {
        sessions.values.sorted { $0.lastEventAt > $1.lastEventAt }
    }

    var primarySession: Session? {
        activeSessions.first
    }

    func ingest(_ notification: HookNotification) {
        let key = "\(notification.source ?? "unknown")/\(notification.sessionId ?? "unknown")"
        let sid = notification.sessionId ?? "unknown"
        let cwd = notification.cwd ?? "/"
        let at = Date(timeIntervalSince1970: Double(notification.timestampEpochMs) / 1000.0)

        switch notification.type {
        case .sessionStart:
            sessions[key] = Session(id: sid, cwd: cwd, startedAt: at, model: notification.model, source: notification.source)
        case .sessionEnd:
            sessions.removeValue(forKey: key)

        case .preToolUse:
            ensureSession(key: key, sid: sid, cwd: cwd, at: at, source: notification.source)
                .handlePreToolUse(toolUseId: notification.toolUseId ?? UUID().uuidString,
                                  toolName: notification.toolName ?? "Unknown",
                                  inputPreview: notification.inputPreview ?? "", at: at)
        case .postToolUse:
            sessions[key]?.handlePostToolUse(toolUseId: notification.toolUseId ?? "",
                                             durationMs: notification.durationMs, at: at)
        case .postToolUseFailure:
            sessions[key]?.handlePostToolFailure(toolUseId: notification.toolUseId ?? "",
                                                 durationMs: notification.durationMs,
                                                 error: notification.error, at: at)
        case .userPromptSubmit:
            ensureSession(key: key, sid: sid, cwd: cwd, at: at, source: notification.source)
                .handleUserPromptSubmit(prompt: notification.prompt, at: at)
        case .stop:
            sessions[key]?.handleStop(at: at)
        case .stopFailure:
            sessions[key]?.lastFailureAt = at
        case .subagentStart:
            ensureSession(key: key, sid: sid, cwd: cwd, at: at, source: notification.source)
                .handleSubagentStart(agentId: notification.agentId ?? UUID().uuidString, agentType: "", at: at)
        case .subagentStop:
            sessions[key]?.handleSubagentStop(agentId: notification.agentId ?? "", at: at)
        case .preCompact, .cwdChanged:
            sessions[key]?.lastEventAt = max(sessions[key]?.lastEventAt ?? at, at)
        }

        if let path = notification.transcriptPath, sessions[key]?.transcriptPath != path {
            sessions[key]?.transcriptPath = path
        }
        objectWillChange.send()
    }

    private func ensureSession(key: String, sid: String, cwd: String, at: Date, source: String?) -> Session {
        if let existing = sessions[key] { return existing }
        let session = Session(id: sid, cwd: cwd, startedAt: at, source: source)
        sessions[key] = session
        return session
    }

    private func startHeartbeat() {
        let t = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .background))
        t.schedule(deadline: .now() + 1, repeating: 1)
        t.setEventHandler { [weak self] in
            DispatchQueue.main.async {
                self?.now = Date()
                self?.tick()
            }
        }
        t.resume()
        heartbeat = t
    }

    private func tick() {
        let nowDate = Date()

        for key in sessions.filter({ $0.value.lastEventAt < nowDate - Self.sessionStaleWindow }).map(\.key) {
            sessions.removeValue(forKey: key)
        }

        for (_, session) in sessions {
            if let tool = session.currentTool, tool.isRunning, tool.startedAt < nowDate - Self.toolStaleWindow {
                tool.endedAt = tool.startedAt.addingTimeInterval(Self.toolStaleWindow)
                tool.result = .succeeded
                session.toolHistory.append(tool)
                if session.toolHistory.count > Session.toolHistoryCap {
                    session.toolHistory.removeFirst(session.toolHistory.count - Session.toolHistoryCap)
                }
                session.currentTool = nil
            }

            if session.currentTool == nil, !session.didFlashForCurrentIdle,
               session.lastEventAt < nowDate - Self.idleFlashThreshold,
               session.state == .active || session.state == .idle {
                session.lastIdleFlashAt = nowDate
                session.didFlashForCurrentIdle = true
                session.state = .idle
            }
        }
        objectWillChange.send()
    }
}
