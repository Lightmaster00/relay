import AppKit
import SwiftUI

/// Ring gauge drawn in the menu bar: how much of the 5-hour window is left.
enum MenuBarIcon {
    static func image(fraction: Double?, needsYou: Bool) -> NSImage {
        let size = CGSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let ring = rect.insetBy(dx: 2, dy: 2)
            let center = CGPoint(x: ring.midX, y: ring.midY)
            let radius = ring.width / 2
            let track = NSBezierPath(ovalIn: ring)
            track.lineWidth = 2.2
            NSColor.labelColor.withAlphaComponent(0.28).setStroke()
            track.stroke()
            if let used = fraction {
                let left = max(0, 1 - used)
                let arc = NSBezierPath()
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - 360 * left, clockwise: true)
                arc.lineWidth = 2.2
                arc.lineCapStyle = .round
                (left < 0.15 ? NSColor.systemRed : left < 0.35 ? NSColor.systemOrange : NSColor.labelColor).setStroke()
                arc.stroke()
            }
            if needsYou {
                NSColor.systemOrange.setFill()
                NSBezierPath(ovalIn: CGRect(x: rect.maxX - 6, y: rect.maxY - 6, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}

@MainActor
struct MenuPanelView: View {
    @ObservedObject var usage: UsageModel
    @ObservedObject var store: SessionStore
    @ObservedObject var breaks: BreakController
    @ObservedObject var prefs = Prefs.shared
    let hooksInstalled: Bool
    let actions: MenuActions

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            usageSection
            if !store.pending.isEmpty {
                section(S.needsYouHeader, count: store.pending.count) {
                    ForEach(store.pending) { request in
                        PermissionCard(request: request) { store.answer(request.id, $0) }
                    }
                }
            }
            section(S.sessionsHeader, count: store.sessions.count) {
                if !hooksInstalled {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(S.connectPrompt).font(.callout).foregroundStyle(.secondary)
                        Button(S.connectClaude) { actions.connect() }
                    }
                } else if store.sessions.isEmpty {
                    Text(S.noSessions).font(.callout).foregroundStyle(.secondary)
                } else {
                    ForEach(store.sessions.prefix(8)) { session in
                        SessionRow(session: session) { actions.reveal(session) }
                    }
                }
            }
            Divider()
            HStack {
                Button { actions.openWorkspace() } label: { Label(S.workspace, systemImage: "rectangle.split.3x1") }
                Spacer()
                if prefs.breaksEnabled {
                    Label(S.focusMinutes(breaks.activeMinutes), systemImage: "timer")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button { actions.settings() } label: { Image(systemName: "gearshape") }.help(S.settingsMenu)
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }.help(S.quit)
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
        .frame(width: 380)
    }

    @ViewBuilder private var usageSection: some View {
        let snap = usage.snapshot
        section(S.usageHeader, count: nil) {
            if let block = snap.block {
                let now = Date()
                HStack(alignment: .firstTextBaseline) {
                    if let used = snap.usedFraction {
                        Text("\(Int(((1 - used) * 100).rounded())) %")
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                        Text(S.left + (snap.limitIsEstimate ? " *" : "")).foregroundStyle(.secondary)
                    } else {
                        Text(TokenFormat.short(block.tokens))
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                        Text(S.tokens).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(S.resetsIn(Durations.short(block.end.timeIntervalSince(now)))).font(.callout)
                        Text(S.sessionTokens(TokenFormat.short(block.tokens))).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let limit = snap.limit {
                    ProgressView(value: min(1, Double(block.tokens) / Double(limit)))
                        .tint(paceColor(UsageMath.pace(block: block, limit: limit, now: now)))
                    let pace = UsageMath.pace(block: block, limit: limit, now: now)
                    HStack {
                        Text(pace > 0.05 ? S.ahead(Int(pace * 100)) : pace < -0.05 ? S.behind(Int(-pace * 100)) : S.onPace)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(paceColor(pace))
                        Spacer()
                        if let at = UsageMath.projectedLimitDate(block: block, limit: limit, now: now) {
                            Text(S.limitAt(at.formatted(date: .omitted, time: .shortened)))
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                }
            } else {
                Text(S.noActiveWindow).font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Text(S.today(TokenFormat.short(snap.todayTokens)))
                Spacer()
                Text(S.week(TokenFormat.short(snap.weekTokens)))
            }
            .font(.caption).foregroundStyle(.secondary)
            if snap.limitIsEstimate && snap.limit != nil {
                Text(S.estimateNote).font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }

    private func paceColor(_ pace: Double) -> Color {
        pace > 0.15 ? .red : pace > 0.05 ? .orange : .green
    }

    private func section<Content: View>(_ title: String, count: Int?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title.uppercased()).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                if let count, count > 0 {
                    Text("\(count)").font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                }
            }
            content()
        }
    }
}

struct SessionRow: View {
    let session: AgentSession
    let open: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: session.state.symbol)
                    .foregroundStyle(color)
                    .frame(width: 16)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                    HStack(spacing: 6) {
                        Text(session.project)
                        Text("·")
                        Text(session.state.title).foregroundStyle(color)
                        Text("·")
                        Text(session.updatedAt, style: .relative)
                    }
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(hover ? 0.07 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }

    private var color: Color {
        switch session.state {
        case .needsYou: return .orange
        case .working: return .blue
        case .finished: return .green
        case .idle: return .secondary
        }
    }
}

/// What the panel's buttons do (implemented by the app delegate).
@MainActor
struct MenuActions {
    let connect: () -> Void
    let reveal: (AgentSession) -> Void
    let openWorkspace: () -> Void
    let settings: () -> Void
}
