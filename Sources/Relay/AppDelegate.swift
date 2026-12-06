import AppKit
import Carbon
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Prefs.shared
    let usage = UsageModel()
    let store = SessionStore()
    private(set) var breaks: BreakController!
    private var server: HookServer!
    private var cards: CardsController!
    private var workspace: WorkspaceModel!
    private var workspaceWindow: WorkspaceWindowController!
    private var settings: SettingsWindowController!
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var hotKeys: [UInt32?] = []
    private var bag = Set<AnyCancellable>()

    var hookURL: String { server.url }

    func applicationDidFinishLaunching(_ notification: Notification) {
        server = HookServer(port: prefs.hookPort, token: prefs.hookToken) { [weak self] json, reply in
            self?.store.handle(json, reply: reply)
        }
        server.start()
        breaks = BreakController()
        cards = CardsController(store: store)
        workspace = WorkspaceModel(store: store)
        workspaceWindow = WorkspaceWindowController(model: workspace)
        settings = SettingsWindowController(app: self)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "Relay.Main"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.setAccessibilityLabel("Relay")
        popover.behavior = .transient
        popover.animates = true

        Publishers.Merge3(
            usage.$snapshot.map { _ in () },
            store.$sessions.map { _ in () },
            prefs.$showPercentInMenuBar.map { _ in () }
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.updateStatusItem() }
        .store(in: &bag)
        updateStatusItem()

        registerHotKeys()
        prefs.$hotkeysEnabled.dropFirst()
            .sink { [weak self] _ in DispatchQueue.main.async { self?.registerHotKeys() } }
            .store(in: &bag)
        prefs.$tokenLimit.dropFirst()
            .sink { [weak self] _ in DispatchQueue.main.async { self?.usage.recompute() } }
            .store(in: &bag)
        Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.prune() }
        }

        Notifier.requestAuthorization()
        Updater.startAutomaticChecks()
        if !prefs.onboarded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.welcome() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        workspaceWindow.show()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    // MARK: Menu bar

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let snap = usage.snapshot
        button.image = MenuBarIcon.image(fraction: snap.usedFraction, needsYou: store.needsYouCount > 0)
        if prefs.showPercentInMenuBar, let used = snap.usedFraction, snap.block != nil {
            button.title = " \(Int(((1 - used) * 100).rounded()))%"
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        } else {
            button.title = ""
        }
    }

    @objc private func togglePanel() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        usage.refresh()
        let actions = MenuActions(
            connect: { [weak self] in self?.popover.performClose(nil); self?.connect() },
            reveal: { [weak self] session in self?.popover.performClose(nil); self?.reveal(session) },
            openWorkspace: { [weak self] in self?.popover.performClose(nil); self?.workspaceWindow.show() },
            settings: { [weak self] in self?.popover.performClose(nil); self?.settings.show() }
        )
        let view = MenuPanelView(usage: usage, store: store, breaks: breaks,
                                 hooksInstalled: HookInstaller.installed, actions: actions)
        popover.contentViewController = NSHostingController(rootView: view)
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func reveal(_ session: AgentSession) {
        if let pane = workspace.panes.first(where: { workspace.session(for: $0)?.id == session.id }),
           let index = workspace.panes.firstIndex(where: { $0.id == pane.id }) {
            workspaceWindow.show()
            workspace.focus(index: index)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: session.cwd)])
        }
    }

    // MARK: Claude Code connection

    func connect() {
        let alert = NSAlert()
        alert.messageText = S.connectTitle
        alert.informativeText = S.connectDetail
        alert.addButton(withTitle: S.connectClaude)
        alert.addButton(withTitle: S.cancel)
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try HookInstaller.install(url: server.url, token: prefs.hookToken)
            let done = NSAlert()
            done.messageText = S.connectedTitle
            done.informativeText = S.connectedDetail
            done.runModal()
        } catch {
            showError(S.connectFailed, error)
        }
    }

    func disconnect() {
        do { try HookInstaller.uninstall() } catch { showError(S.connectFailed, error) }
    }

    // MARK: Shortcuts

    private func registerHotKeys() {
        for id in hotKeys { HotKeyCenter.shared.unregister(id) }
        hotKeys = []
        guard prefs.hotkeysEnabled else { return }
        let mods = controlKey | optionKey | cmdKey
        hotKeys.append(HotKeyCenter.shared.register(keyCode: kVK_ANSI_A, modifiers: mods) { [weak self] in
            self?.togglePanel()
        })
        hotKeys.append(HotKeyCenter.shared.register(keyCode: kVK_ANSI_W, modifiers: mods) { [weak self] in
            self?.workspaceWindow.show()
        })
    }

    // MARK: First launch

    private func welcome() {
        prefs.onboarded = true
        let alert = NSAlert()
        alert.messageText = S.welcomeTitle
        alert.informativeText = S.welcomeText
        alert.icon = NSApp.applicationIconImage
        alert.addButton(withTitle: S.connectClaude)
        alert.addButton(withTitle: S.welcomeLater)
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            do {
                try HookInstaller.install(url: server.url, token: prefs.hookToken)
            } catch {
                showError(S.connectFailed, error)
            }
        }
    }
}
