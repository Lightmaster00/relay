import AppKit
import SwiftUI

/// Counts continuous activity; a pause of a few minutes counts as a break.
struct BreakClock: Equatable {
    var activeSeconds: TimeInterval = 0
    var snoozedUntil: Date?

    /// Idle this long (keyboard/mouse) = you already took a break.
    static let restThreshold: TimeInterval = 4 * 60

    mutating func tick(elapsed: TimeInterval, idleFor: TimeInterval) {
        if idleFor >= Self.restThreshold {
            activeSeconds = 0
        } else if idleFor < 60 {
            activeSeconds += elapsed
        }
    }

    func isDue(every minutes: Double, now: Date) -> Bool {
        if let snoozedUntil, now < snoozedUntil { return false }
        return activeSeconds >= minutes * 60
    }
}

@MainActor
final class BreakController: ObservableObject {
    @Published private(set) var clock = BreakClock()
    @Published private(set) var breakEnds: Date?
    private var timer: Timer?
    private var panel: FloatingPanel?
    private let prefs = Prefs.shared
    private let tickLength: TimeInterval = 15

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: tickLength, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    var activeMinutes: Int { Int(clock.activeSeconds / 60) }

    private static var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    private func tick() {
        if let ends = breakEnds {
            if Date() >= ends { endBreak() }
            return
        }
        clock.tick(elapsed: tickLength, idleFor: Self.idleSeconds)
        guard prefs.breaksEnabled, panel == nil, clock.isDue(every: prefs.breakEvery, now: Date()) else { return }
        showCard()
    }

    func startBreak() {
        breakEnds = Date().addingTimeInterval(prefs.breakLength * 60)
        clock.activeSeconds = 0
        showCard()
    }

    func snooze() {
        clock.snoozedUntil = Date().addingTimeInterval(10 * 60)
        closeCard()
    }

    func skip() {
        clock.activeSeconds = 0
        closeCard()
    }

    func endBreak() {
        breakEnds = nil
        clock.activeSeconds = 0
        closeCard()
        Notifier.post(title: S.breakOverTitle, body: S.breakOverBody, id: "break-over")
    }

    private func showCard() {
        closeCard()
        let host = FirstMouseHostingView(rootView: BreakCard(controller: self))
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        let p = FloatingPanel(size: size)
        p.contentView = host
        let vf = NSScreen.underMouse.visibleFrame
        p.setFrameOrigin(CGPoint(x: vf.maxX - size.width - 8, y: vf.maxY - size.height - 8))
        p.orderFrontRegardless()
        panel = p
    }

    private func closeCard() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private struct BreakCard: View {
    @ObservedObject var controller: BreakController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let ends = controller.breakEnds {
                Label(S.onBreak, systemImage: "cup.and.saucer.fill").font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Durations.short(ends.timeIntervalSince(context.date)))
                        .font(.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit())
                }
                Text(S.onBreakBody).font(.callout).foregroundStyle(.secondary)
                Button(S.backToWork) { controller.endBreak() }
            } else {
                Label(S.breakTitle, systemImage: "figure.walk").font(.headline)
                Text(S.breakBody(controller.activeMinutes)).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(S.takeBreak) { controller.startBreak() }.keyboardShortcut(.defaultAction)
                    Button(S.snooze) { controller.snooze() }
                    Button(S.skip) { controller.skip() }
                }
            }
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .hudBackground(cornerRadius: 16)
        .padding(14)
    }
}
