import SwiftUI

extension DynamicIslandView {
    static let idleFlashDuration: TimeInterval = 1.5

    var idleFlashOpacity: Double? {
        guard let session = store.primarySession, let firedAt = session.lastIdleFlashAt else { return nil }
        let elapsed = store.now.timeIntervalSince(firedAt)
        guard elapsed >= 0 && elapsed < Self.idleFlashDuration else { return nil }
        return 0.9 * (1.0 - elapsed / Self.idleFlashDuration)
    }

    var notchHalo: some View {
        let g = notch
        let ear = g.hasNotch ? g.cornerRadius * 0.35 : 0
        let hasActive = hasActiveSessions

        return TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { ctx in
            if hasActive {
                let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.0) / 3.0
                let wave = (sin(phase * 2 * .pi) + 1) / 2
                let opacity = 0.5 + 0.5 * wave
                NotchHaloShape(cornerRadius: g.cornerRadius, hasNotch: g.hasNotch, earExtension: ear)
                    .stroke(Color.green.opacity(opacity), lineWidth: 1.8)
                    .shadow(color: Color.green.opacity(opacity * 0.85), radius: 6)
                    .shadow(color: Color.green.opacity(opacity * 0.55), radius: 10)
                    .shadow(color: Color.green.opacity(opacity * 0.35), radius: 18)
            } else {
                NotchHaloShape(cornerRadius: g.cornerRadius, hasNotch: g.hasNotch, earExtension: ear)
                    .stroke(Color.yellow.opacity(0.85), lineWidth: 1.4)
                    .shadow(color: Color.yellow.opacity(0.4), radius: 4)
                    .shadow(color: Color.yellow.opacity(0.25), radius: 10)
                    .shadow(color: Color.yellow.opacity(0.15), radius: 18)
            }
        }
        .frame(width: g.width + ear * 2, height: g.hasNotch ? g.height : 2)
    }

    var failureHalo: some View {
        let g = notch
        let ear = g.hasNotch ? g.cornerRadius * 0.35 : 0
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { ctx in
            let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.0) / 2.0
            let wave = (sin(phase * 2 * .pi) + 1) / 2
            let opacity = 0.5 + 0.5 * wave
            NotchHaloShape(cornerRadius: g.cornerRadius, hasNotch: g.hasNotch, earExtension: ear)
                .stroke(Color.red.opacity(opacity), lineWidth: 2.0)
                .shadow(color: Color.red.opacity(opacity * 0.85), radius: 6)
                .shadow(color: Color.red.opacity(opacity * 0.55), radius: 14)
        }
        .frame(width: g.width + ear * 2, height: g.hasNotch ? g.height : 2)
    }

    var planAwaitingHalo: some View {
        let g = notch
        let ear = g.hasNotch ? g.cornerRadius * 0.35 : 0
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { ctx in
            let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
            let wave = (sin(phase * 2 * .pi) + 1) / 2
            let opacity = 0.45 + 0.5 * wave
            NotchHaloShape(cornerRadius: g.cornerRadius, hasNotch: g.hasNotch, earExtension: ear)
                .stroke(Color.purple.opacity(opacity), lineWidth: 1.8)
                .shadow(color: Color.purple.opacity(opacity * 0.85), radius: 5)
                .shadow(color: Color.purple.opacity(opacity * 0.55), radius: 12)
                .shadow(color: Color.purple.opacity(opacity * 0.35), radius: 20)
        }
        .frame(width: g.width + ear * 2, height: g.hasNotch ? g.height : 2)
    }

    func idleFlashOverlay(opacity: Double) -> some View {
        let g = notch
        let ear = g.hasNotch ? g.cornerRadius * 0.35 : 0
        return NotchHaloShape(cornerRadius: g.cornerRadius, hasNotch: g.hasNotch, earExtension: ear)
            .stroke(Color.yellow.opacity(opacity), lineWidth: 2.0)
            .shadow(color: Color.yellow.opacity(opacity * 0.85), radius: 6)
            .shadow(color: Color.yellow.opacity(opacity * 0.55), radius: 14)
            .frame(width: g.width + ear * 2, height: g.hasNotch ? g.height : 2)
    }
}
