import AppKit
import Combine
import SwiftUI

/// Floating cards in the top right corner: "Claude wants to run …" with the answers.
@MainActor
final class CardsController {
    private let store: SessionStore
    private var panel: FloatingPanel?
    private var host: FirstMouseHostingView<CardStack>?
    private var bag = Set<AnyCancellable>()

    init(store: SessionStore) {
        self.store = store
        store.$pending
            .sink { [weak self] _ in DispatchQueue.main.async { self?.update() } }
            .store(in: &bag)
    }

    private func update() {
        guard Prefs.shared.permissionCards, !store.pending.isEmpty else {
            panel?.orderOut(nil)
            return
        }
        if panel == nil {
            let host = FirstMouseHostingView(rootView: CardStack(store: store))
            let p = FloatingPanel(size: CGSize(width: 380, height: 200))
            p.contentView = host
            self.host = host
            panel = p
        }
        guard let panel, let host else { return }
        DispatchQueue.main.async {
            let size = host.fittingSize
            let vf = NSScreen.main?.visibleFrame ?? NSScreen.underMouse.visibleFrame
            panel.setFrame(CGRect(x: vf.maxX - size.width - 4, y: vf.maxY - size.height - 4,
                                  width: size.width, height: size.height), display: true)
            host.frame = CGRect(origin: .zero, size: size)
            panel.orderFrontRegardless()
        }
    }
}

struct CardStack: View {
    @ObservedObject var store: SessionStore

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ForEach(store.pending.prefix(3)) { request in
                PermissionCard(request: request) { store.answer(request.id, $0) }
            }
            if store.pending.count > 3 {
                Text(S.moreWaiting(store.pending.count - 3))
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .hudBackground(cornerRadius: 8)
            }
        }
        .padding(14)
        .fixedSize()
    }
}

struct PermissionCard: View {
    let request: PermissionRequest
    let answer: (PermissionAnswer) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill").foregroundStyle(.orange)
                Text(request.project).font(.headline).lineLimit(1)
                Spacer()
                Text(request.tool)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.18)))
            }
            Text(S.wantsTo(request.tool)).font(.callout).foregroundStyle(.secondary)
            Text(request.summary)
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(5)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.07)))
            HStack(spacing: 6) {
                Button(S.allow) { answer(.allow) }.keyboardShortcut(.defaultAction)
                if !request.suggestions.isEmpty {
                    Button(S.allowAlways) { answer(.allowAlways) }
                }
                Button(S.deny, role: .destructive) { answer(.deny) }
                Spacer()
                Button { answer(.terminal) } label: { Image(systemName: "terminal") }
                    .help(S.answerInTerminal)
            }
            .controlSize(.regular)
        }
        .padding(14)
        .frame(width: 350)
        .hudBackground(cornerRadius: 14)
    }
}
