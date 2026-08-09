import SwiftUI

struct DynamicIslandView: View {
    @ObservedObject var store = SessionStore.shared
    @ObservedObject var interaction = IslandInteractionState.shared
    @State private var screenVersion: Int = 0

    var notch: NotchGeometry {
        _ = screenVersion
        return NotchGeometry.from(screen: DynamicIslandPreferences.targetScreen())
    }

    var displaySessions: [Session] { store.activeSessions }

    var hasActiveSessions: Bool {
        store.activeSessions.contains { $0.state == .active || $0.currentTool != nil }
    }

    static let failureHaloDuration: TimeInterval = 10

    var hasRecentFailure: Bool {
        store.activeSessions.contains { s in
            guard let f = s.lastFailureAt else { return false }
            return store.now.timeIntervalSince(f) < Self.failureHaloDuration
        }
    }

    var body: some View {
        let planSessions = store.activeSessions.filter { $0.inPlanMode || $0.planNeedsDecision }

        ZStack(alignment: .top) {
            if hasRecentFailure {
                failureHalo
                    .allowsHitTesting(false)
                    .transition(.opacity)
            } else if !planSessions.isEmpty {
                planAwaitingHalo
                    .allowsHitTesting(false)
                    .transition(.opacity)
            } else if interaction.isHovering && !displaySessions.isEmpty {
                EmptyView()
            } else {
                notchHalo
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            if let opacity = idleFlashOpacity {
                idleFlashOverlay(opacity: opacity)
                    .allowsHitTesting(false)
            }

            if interaction.isHovering && !displaySessions.isEmpty {
                multiRowPill(displaySessions)
                    .transition(pillTransition)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.22, dampingFraction: 0.82), value: interaction.isHovering)
        .animation(.easeInOut(duration: 0.18), value: interaction.isHovering)
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screenVersion &+= 1
        }
    }

    var pillTransition: AnyTransition {
        .scale(scale: 0.88, anchor: .top).combined(with: .opacity)
    }
}
