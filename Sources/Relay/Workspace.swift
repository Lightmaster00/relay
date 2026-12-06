import AppKit
import Combine
import SwiftTerm
import SwiftUI

/// Terminal that remembers when it last printed something.
final class AgentTerminalView: LocalProcessTerminalView {
    var onOutput: (() -> Void)?

    override func dataReceived(slice: ArraySlice<UInt8>) {
        super.dataReceived(slice: slice)
        onOutput?()
    }
}

/// One agent running in the workspace.
@MainActor
final class Pane: ObservableObject, Identifiable, LocalProcessTerminalViewDelegate {
    let id = UUID()
    let agent: AgentKind
    let directory: String
    let terminal: AgentTerminalView
    let startedAt = Date()
    @Published var terminalTitle = ""
    @Published var lastOutput = Date.distantPast
    @Published var exited = false

    init(agent: AgentKind, directory: String) {
        self.agent = agent
        self.directory = directory
        terminal = AgentTerminalView(frame: CGRect(x: 0, y: 0, width: 600, height: 400))
        terminal.font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular)
        terminal.processDelegate = self
        terminal.onOutput = { [weak self] in
            MainActor.assumeIsolated { self?.lastOutput = Date() }
        }
        start()
    }

    var project: String { (directory as NSString).lastPathComponent }

    func start() {
        exited = false
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        var args = ["-l", "-i"]
        if let command = agent.command {
            // When the agent quits, the pane keeps a shell open in the same folder.
            args += ["-c", "\(command); exec \(shell) -l -i"]
        }
        var env = Terminal.getEnvironmentVariables(termName: "xterm-256color")
        env.append("RELAY_PANE=\(id.uuidString)")
        if let path = ProcessInfo.processInfo.environment["PATH"] { env.append("PATH=\(path)") }
        terminal.startProcess(executable: shell, args: args, environment: env,
                              execName: "-" + (shell as NSString).lastPathComponent,
                              currentDirectory: directory)
    }

    func stop() {
        terminal.process?.terminate()
    }

    // MARK: LocalProcessTerminalViewDelegate

    nonisolated func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    nonisolated func setTerminalTitle(source: LocalProcessTerminalView, title: String) {
        DispatchQueue.main.async { [weak self] in self?.terminalTitle = title }
    }

    nonisolated func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

    nonisolated func processTerminated(source: TerminalView, exitCode: Int32?) {
        DispatchQueue.main.async { [weak self] in self?.exited = true }
    }
}

/// The agents shown side by side.
@MainActor
final class WorkspaceModel: ObservableObject {
    @Published private(set) var panes: [Pane] = []
    @Published var focused: UUID?
    let store: SessionStore
    private let prefs = Prefs.shared
    private var restored = false

    init(store: SessionStore) {
        self.store = store
    }

    func restoreIfNeeded() {
        guard !restored else { return }
        restored = true
        for saved in prefs.panes where FileManager.default.fileExists(atPath: saved.directory) {
            panes.append(Pane(agent: saved.agent, directory: saved.directory))
        }
        focused = panes.first?.id
    }

    func add(_ agent: AgentKind, directory: String) {
        let pane = Pane(agent: agent, directory: directory)
        panes.append(pane)
        focused = pane.id
        save()
    }

    func close(_ pane: Pane) {
        pane.stop()
        panes.removeAll { $0.id == pane.id }
        if focused == pane.id { focused = panes.last?.id }
        save()
    }

    private func save() {
        prefs.panes = panes.map { SavedPane(agent: $0.agent, directory: $0.directory) }
    }

    /// The Claude Code session running in a pane (same folder, started after the pane).
    func session(for pane: Pane) -> AgentSession? {
        guard pane.agent == .claude else { return nil }
        return store.sessions
            .filter { $0.cwd == pane.directory && $0.updatedAt >= pane.startedAt }
            .max { $0.updatedAt < $1.updatedAt }
    }

    func state(of pane: Pane, now: Date) -> AgentState {
        if let session = session(for: pane) { return session.state }
        if pane.exited { return .finished }
        return now.timeIntervalSince(pane.lastOutput) < 2.5 ? .working : .idle
    }

    func title(of pane: Pane) -> String {
        if let session = session(for: pane), session.firstPrompt != nil { return session.title }
        let t = pane.terminalTitle.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? pane.agent.name : t
    }

    func chooseFolderAndAdd(_ agent: AgentKind) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = S.open
        panel.message = S.chooseProject
        if let last = prefs.panes.last?.directory { panel.directoryURL = URL(fileURLWithPath: last) }
        if panel.runModal() == .OK, let url = panel.url {
            add(agent, directory: url.path)
        }
    }

    func focus(index: Int) {
        guard panes.indices.contains(index) else { return }
        focused = panes[index].id
        panes[index].terminal.window?.makeFirstResponder(panes[index].terminal)
    }
}

@MainActor
final class WorkspaceWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let model: WorkspaceModel

    init(model: WorkspaceModel) {
        self.model = model
    }

    func show() {
        model.restoreIfNeeded()
        if window == nil {
            let host = NSHostingController(rootView: WorkspaceView(model: model, store: model.store))
            let w = NSWindow(contentViewController: host)
            w.title = S.workspace
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.setContentSize(CGSize(width: 1280, height: 780))
            w.minSize = CGSize(width: 640, height: 400)
            w.setFrameAutosaveName("RelayWorkspace")
            w.isReleasedWhenClosed = false
            w.delegate = self
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    nonisolated func windowWillClose(_ notification: Notification) {
        DispatchQueue.main.async {
            // Back to a menu bar app; the agents keep running.
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

// MARK: - Views

struct TerminalHost: NSViewRepresentable {
    let terminal: AgentTerminalView

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        terminal.translatesAutoresizingMaskIntoConstraints = true
        terminal.autoresizingMask = [.width, .height]
        terminal.frame = container.bounds
        container.addSubview(terminal)
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if terminal.superview !== nsView {
            terminal.removeFromSuperview()
            terminal.frame = nsView.bounds
            nsView.addSubview(terminal)
        }
    }
}

struct WorkspaceView: View {
    @ObservedObject var model: WorkspaceModel
    @ObservedObject var store: SessionStore

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if model.panes.isEmpty {
                empty
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    grid(now: context.date)
                }
            }
        }
        .frame(minWidth: 640, minHeight: 400)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Text(S.workspace).font(.headline).padding(.leading, 72)
            Text(S.panesCount(model.panes.count)).foregroundStyle(.secondary).font(.callout)
            Spacer()
            ForEach(AgentKind.allCases) { agent in
                Button { model.chooseFolderAndAdd(agent) } label: {
                    Label(agent.name, systemImage: agent.symbol)
                }
                .help(S.newPane(agent.name))
            }
            ForEach(0..<min(9, model.panes.count), id: \.self) { i in
                Button("") { model.focus(index: i) }
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .frame(width: 0, height: 0).opacity(0)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
    }

    private var empty: some View {
        VStack(spacing: 14) {
            Image(systemName: "rectangle.split.3x1").font(.system(size: 44, weight: .light)).foregroundStyle(.secondary)
            Text(S.emptyWorkspace).font(.title3.weight(.semibold))
            Text(S.emptyWorkspaceBody).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420)
            HStack {
                ForEach(AgentKind.allCases) { agent in
                    Button { model.chooseFolderAndAdd(agent) } label: { Label(agent.name, systemImage: agent.symbol) }
                        .controlSize(.large)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func grid(now: Date) -> some View {
        let columns = min(3, model.panes.count)
        let rows = stride(from: 0, to: model.panes.count, by: columns).map { Array(model.panes[$0..<min($0 + columns, model.panes.count)]) }
        return VStack(spacing: 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 1) {
                    ForEach(row) { pane in
                        PaneView(pane: pane, model: model, now: now)
                    }
                }
            }
        }
        .background(SwiftUI.Color.primary.opacity(0.12))
    }
}

struct PaneView: View {
    @ObservedObject var pane: Pane
    @ObservedObject var model: WorkspaceModel
    let now: Date

    var body: some View {
        let state = model.state(of: pane, now: now)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: state.symbol).foregroundStyle(color(state))
                Text(model.title(of: pane)).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                Text(pane.project).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Text(state.title).font(.system(size: 11, weight: .medium)).foregroundStyle(color(state))
                if pane.exited {
                    Button { pane.start() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless).help(S.restart)
                }
                Button { model.close(pane) } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless).help(S.closePane)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(model.focused == pane.id ? SwiftUI.Color.accentColor.opacity(0.14) : SwiftUI.Color(nsColor: .windowBackgroundColor))
            .onTapGesture { model.focused = pane.id }
            TerminalHost(terminal: pane.terminal)
        }
        .background(SwiftUI.Color(nsColor: .textBackgroundColor))
        .overlay(alignment: .top) {
            if state == .needsYou { Rectangle().fill(SwiftUI.Color.orange).frame(height: 2) }
        }
    }

    private func color(_ state: AgentState) -> SwiftUI.Color {
        switch state {
        case .needsYou: return .orange
        case .working: return .blue
        case .finished: return .green
        case .idle: return .secondary
        }
    }
}
