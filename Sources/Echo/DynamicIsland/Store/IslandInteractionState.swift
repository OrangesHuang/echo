import Foundation
import Combine

final class IslandInteractionState: ObservableObject {
    static let shared = IslandInteractionState()
    @Published var isHovering: Bool = false
    private init() {}
}
