import Foundation
import Combine

enum SessionState {
    case active
    case idle
    case ended
}

final class Session: Identifiable, ObservableObject {
    let id: String
    let cwd: String
    let startedAt: Date

    var model: String?
    var source: String?
    var lastEventAt: Date
    var state: SessionState = .active

    var currentTool: ToolExecution?
    var toolHistory: [ToolExecution] = []
    var subagents: [Subagent] = []
    var lastUserPrompt: String?
    var lastFailureAt: Date?

    var inPlanMode: Bool = false
    var planNeedsDecision: Bool = false
    var planProposedAt: Date?
    var transcriptPath: String?

    var didFlashForCurrentIdle: Bool = false
    var lastIdleFlashAt: Date?

    static let toolHistoryCap = 8

    var projectName: String {
        let url = URL(fileURLWithPath: cwd)
        return url.lastPathComponent.isEmpty ? cwd : url.lastPathComponent
    }

    init(id: String, cwd: String, startedAt: Date, model: String? = nil, source: String? = nil) {
        self.id = id
        self.cwd = cwd
        self.startedAt = startedAt
        self.lastEventAt = startedAt
        self.model = model
        self.source = source
    }

    func touch(_ at: Date) {
        lastEventAt = max(lastEventAt, at)
        didFlashForCurrentIdle = false
        if state == .idle { state = .active }
    }

    func handlePreToolUse(toolUseId: String, toolName: String, inputPreview: String, at: Date) {
        touch(at)
        if let prev = currentTool, prev.id != toolUseId {
            prev.endedAt = at
            prev.result = .succeeded
            appendToHistory(prev)
        }
        currentTool = ToolExecution(id: toolUseId, name: toolName, inputPreview: inputPreview, startedAt: at)
        if toolName == "EnterPlanMode" {
            inPlanMode = true
            planProposedAt = at
        } else if toolName == "ExitPlanMode" {
            planNeedsDecision = true
            planProposedAt = at
        }
    }

    func handlePostToolUse(toolUseId: String, durationMs: Int?, at: Date) {
        touch(at)
        guard let tool = currentTool, tool.id == toolUseId else { return }
        tool.endedAt = at
        tool.durationMs = durationMs
        tool.result = .succeeded
        if tool.name == "ExitPlanMode" {
            inPlanMode = false
            planNeedsDecision = false
        }
        appendToHistory(tool)
        currentTool = nil
    }

    func handlePostToolFailure(toolUseId: String, durationMs: Int?, error: String?, at: Date) {
        touch(at)
        guard let tool = currentTool, tool.id == toolUseId else { return }
        tool.endedAt = at
        tool.durationMs = durationMs
        tool.result = .failed(error: error)
        lastFailureAt = at
        appendToHistory(tool)
        currentTool = nil
    }

    func handleStop(at: Date) {
        touch(at)
        currentTool = nil
        state = .idle
        inPlanMode = false
        planNeedsDecision = false
    }

    func handleUserPromptSubmit(prompt: String?, at: Date) {
        touch(at)
        lastUserPrompt = prompt
        inPlanMode = false
        planNeedsDecision = false
    }

    func handleSubagentStart(agentId: String, agentType: String, at: Date) {
        touch(at)
        subagents.append(Subagent(id: agentId, type: agentType))
    }

    func handleSubagentStop(agentId: String, at: Date) {
        touch(at)
        if let idx = subagents.firstIndex(where: { $0.id == agentId }) {
            subagents[idx].isRunning = false
        }
    }

    private func appendToHistory(_ tool: ToolExecution) {
        toolHistory.append(tool)
        if toolHistory.count > Self.toolHistoryCap {
            toolHistory.removeFirst(toolHistory.count - Self.toolHistoryCap)
        }
    }
}
