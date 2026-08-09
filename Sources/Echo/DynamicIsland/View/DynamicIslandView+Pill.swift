import SwiftUI

struct PillShape: Shape {
    let bottomRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRadius))
        p.addArc(center: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY - bottomRadius),
                 radius: bottomRadius, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY - bottomRadius),
                 radius: bottomRadius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()
        return p
    }
}

struct PillBorderShape: Shape {
    let bottomRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - bottomRadius))
        p.addArc(center: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY - bottomRadius),
                 radius: bottomRadius, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY - bottomRadius),
                 radius: bottomRadius, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}

extension DynamicIslandView {
    func wingRow<L: View, R: View>(pillWidth: CGFloat,
                                    @ViewBuilder left: () -> L,
                                    @ViewBuilder right: () -> R) -> some View {
        let n = notch
        let wingMaxWidth = (pillWidth - n.width) / 2 - 14
        return HStack(spacing: 0) {
            HStack(spacing: 5) { left() }
                .frame(maxWidth: wingMaxWidth, alignment: .leading)
                .clipped()
                .padding(.leading, 14)
            Color.clear.frame(width: n.width)
            HStack(spacing: 5) { right() }
                .frame(maxWidth: wingMaxWidth, alignment: .trailing)
                .clipped()
                .padding(.trailing, 14)
        }
        .frame(height: n.height + 2)
    }

    func multiRowPill(_ sessions: [Session]) -> some View {
        let n = notch
        let pillWidth: CGFloat = n.width + 260

        return VStack(spacing: 0) {
            wingRow(pillWidth: pillWidth) {
                Text("SESSIONS")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
            } right: {
                Text("\(sessions.count) active")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
            }

            ForEach(Array(sessions.prefix(6).enumerated()), id: \.element.id) { index, session in
                sessionCard(session)
                if index < min(sessions.count, 6) - 1 {
                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 0.5)
                        .padding(.horizontal, 12)
                }
            }
            Spacer().frame(height: 6)
        }
        .frame(width: pillWidth)
        .background(PillShape(bottomRadius: 18).fill(Color.black.opacity(0.95)))
        .overlay(PillBorderShape(bottomRadius: 18).stroke(Color.white.opacity(0.1), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
    }

    func sessionCard(_ session: Session) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(session.projectName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if let source = session.source, !source.isEmpty {
                    Text(source.uppercased())
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }

                if let model = session.model, !model.isEmpty {
                    Text(model)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.cyan.opacity(0.8))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.cyan.opacity(0.1)))
                }

                Spacer()
                stateBadge(session)
            }

            if let tool = session.currentTool {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                    Text(tool.name)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))
                    if !tool.inputPreview.isEmpty {
                        Text(String(tool.inputPreview.prefix(35)))
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                            .lineLimit(1)
                    }
                    Spacer()
                    let elapsed = Int(store.now.timeIntervalSince(tool.startedAt))
                    Text(formatElapsed(elapsed))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.white.opacity(0.5))
                }
            } else if let last = session.toolHistory.last {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.gray)
                        .frame(width: 6, height: 6)
                    Text(last.name)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                    if !last.inputPreview.isEmpty {
                        Text(String(last.inputPreview.prefix(30)))
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.35))
                            .lineLimit(1)
                    }
                    Spacer()
                    if let ended = last.endedAt {
                        let ago = Int(store.now.timeIntervalSince(ended))
                        Text("\(formatElapsed(ago)) ago")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.white.opacity(0.35))
                    }
                }
            } else {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.yellow)
                        .frame(width: 6, height: 6)
                    Text("no tool activity yet")
                        .font(.system(size: 10).italic())
                        .foregroundColor(.white.opacity(0.3))
                    Spacer()
                }
            }

            HStack(spacing: 10) {
                let totalElapsed = Int(store.now.timeIntervalSince(session.startedAt))
                Label(formatElapsed(totalElapsed), systemImage: "clock")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.35))

                let toolCount = session.toolHistory.count + (session.currentTool != nil ? 1 : 0)
                Label("\(toolCount)", systemImage: "wrench")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.35))

                let runningAgents = session.subagents.filter { $0.isRunning }.count
                if runningAgents > 0 {
                    Label("\(runningAgents)", systemImage: "arrow.triangle.branch")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.35))
                }

                if let fail = session.lastFailureAt, store.now.timeIntervalSince(fail) < 120 {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 9))
                        .foregroundColor(.red.opacity(0.6))
                }

                Spacer()

                if session.inPlanMode || session.planNeedsDecision {
                    Text("PLAN")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.purple.opacity(0.7))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.purple.opacity(0.15)))
                }
            }

            if let prompt = session.lastUserPrompt, !prompt.isEmpty {
                Text("> \(String(prompt.prefix(50)))")
                    .font(.system(size: 10).italic())
                    .foregroundColor(.white.opacity(0.3))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(height: 82)
        .background(Color.white.opacity(0.001))
    }

    func stateBadge(_ session: Session) -> some View {
        let (text, color): (String, Color) = {
            if session.planNeedsDecision { return ("awaiting", .purple) }
            if session.inPlanMode { return ("plan", .purple) }
            if let f = session.lastFailureAt, store.now.timeIntervalSince(f) < 10 { return ("error", .red) }
            if session.currentTool != nil { return ("running", .green) }
            if session.state == .idle { return ("idle", .yellow) }
            return ("active", .gray)
        }()
        return Text(text)
            .font(.system(size: 9, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.15)))
    }

    func formatElapsed(_ secs: Int) -> String {
        if secs < 60 { return "\(secs)s" }
        let mins = secs / 60, s = secs % 60
        if mins < 60 { return "\(mins)m\(s)s" }
        return "\(mins / 60)h\(mins % 60)m"
    }
}
