import Foundation

public enum HookProtocol {
    public static let socketPath = "/tmp/echo/hook.sock"
    public static let socketDir  = "/tmp/echo"
}

public enum HookFrameError: Error {
    case truncated
    case oversized(Int)
}

public enum HookFrame {
    public static let maxBodyBytes = 4 * 1024 * 1024

    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let body = try JSONEncoder().encode(value)
        guard body.count <= maxBodyBytes else { throw HookFrameError.oversized(body.count) }
        var header = UInt32(body.count).bigEndian
        var out = Data(bytes: &header, count: 4)
        out.append(body)
        return out
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        guard data.count >= 4 else { throw HookFrameError.truncated }
        let len = data.prefix(4).withUnsafeBytes { Int(UInt32(bigEndian: $0.load(as: UInt32.self))) }
        guard len <= maxBodyBytes else { throw HookFrameError.oversized(len) }
        guard data.count >= 4 + len else { throw HookFrameError.truncated }
        return try JSONDecoder().decode(type, from: data.subdata(in: 4..<(4 + len)))
    }
}

public enum HookNotificationType: String, Codable {
    case sessionStart, sessionEnd
    case stop, stopFailure
    case userPromptSubmit
    case subagentStart, subagentStop
    case preToolUse, postToolUse, postToolUseFailure
    case preCompact, cwdChanged
}

public struct HookNotification: Codable {
    public let v: Int
    public let type: HookNotificationType
    public let source: String?
    public let sessionId: String?
    public let cwd: String?
    public let timestampEpochMs: Int64
    public let toolName: String?
    public let toolUseId: String?
    public let model: String?
    public let reason: String?
    public let durationMs: Int?
    public let error: String?
    public let prompt: String?
    public let agentId: String?
    public let inputPreview: String?
    public let transcriptPath: String?

    public init(type: HookNotificationType, source: String? = nil, sessionId: String?, cwd: String?,
                toolName: String? = nil, toolUseId: String? = nil, model: String? = nil,
                reason: String? = nil, durationMs: Int? = nil, error: String? = nil,
                prompt: String? = nil, agentId: String? = nil,
                inputPreview: String? = nil, transcriptPath: String? = nil) {
        self.v = 2
        self.type = type
        self.source = source
        self.sessionId = sessionId
        self.cwd = cwd
        self.timestampEpochMs = Int64(Date().timeIntervalSince1970 * 1000)
        self.toolName = toolName
        self.toolUseId = toolUseId
        self.model = model
        self.reason = reason
        self.durationMs = durationMs
        self.error = error
        self.prompt = prompt
        self.agentId = agentId
        self.inputPreview = inputPreview
        self.transcriptPath = transcriptPath
    }
}

public struct HookPayload: Codable {
    public let sessionId: String?
    public let transcriptPath: String?
    public let cwd: String?
    public let hookEventName: String?
    public let permissionMode: String?
    public let agentId: String?
    public let toolName: String?
    public let toolInput: AnyCodable?
    public let toolUseId: String?
    public let prompt: String?
    public let model: String?
    public let reason: String?
    public let error: String?

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case transcriptPath = "transcript_path"
        case cwd
        case hookEventName = "hook_event_name"
        case permissionMode = "permission_mode"
        case agentId = "agent_id"
        case toolName = "tool_name"
        case toolInput = "tool_input"
        case toolUseId = "tool_use_id"
        case prompt
        case model
        case reason
        case error
    }
}

public struct AnyCodable: Codable {
    public let value: Any

    public init(_ value: Any) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dict = try? container.decode([String: AnyCodable].self) {
            value = dict.mapValues { $0.value }
        } else {
            value = NSNull()
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case is NSNull:
            try container.encodeNil()
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dict as [String: Any]:
            try container.encode(dict.mapValues { AnyCodable($0) })
        default:
            try container.encodeNil()
        }
    }
}
