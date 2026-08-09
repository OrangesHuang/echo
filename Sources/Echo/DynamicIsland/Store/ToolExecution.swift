import Foundation

final class ToolExecution: Identifiable {
    let id: String
    let name: String
    let inputPreview: String
    let startedAt: Date
    var endedAt: Date?
    var durationMs: Int?
    var result: ToolResult = .running

    var isRunning: Bool { result == .running }

    init(id: String, name: String, inputPreview: String, startedAt: Date) {
        self.id = id
        self.name = name
        self.inputPreview = inputPreview
        self.startedAt = startedAt
    }
}

enum ToolResult: Equatable {
    case running
    case succeeded
    case failed(error: String?)
}
