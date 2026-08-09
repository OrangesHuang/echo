import Foundation

struct Subagent: Identifiable {
    let id: String
    let type: String
    var isRunning: Bool = true
}
