import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private let app: AppDelegate

    init(app: AppDelegate) {
        self.app = app
    }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(app: app))
            let w = NSWindow(contentViewController: host)
            w.title = S.settingsTitle
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

@MainActor
struct SettingsView: View {
    let app: AppDelegate

    var body: some View {
        TabView {
            GeneralTab()
                .tabItem { Label(S.tabGeneral, systemImage: "gearshape") }
            ClaudeTab(app: app)
                .tabItem { Label("Claude Code", systemImage: "asterisk") }
            UsageTab(usage: app.usage)
                .tabItem { Label(S.tabUsage, systemImage: "gauge.with.dots.needle.33percent") }
            AboutTab()
                .tabItem { Label(S.tabAbout, systemImage: "info.circle") }
        }
        .frame(width: 600, height: 500)
    }
}

@MainActor
private struct GeneralTab: View {
    @ObservedObject private var prefs = Prefs.shared
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        Form {
            Section {
                Toggle(S.launchAtLogin, isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in LoginItem.set(on) }
                Toggle(S.showPercent, isOn: $prefs.showPercentInMenuBar)
            }
            Section(S.notificationsHeader) {
                Toggle(S.notifyNeedsYouToggle, isOn: $prefs.notifyNeedsYou)
                Toggle(S.notifyFinishedToggle, isOn: $prefs.notifyFinished)
            }
            Section(S.phoneHeader) {
                Toggle(S.ntfyToggle, isOn: $prefs.ntfyEnabled)
                if prefs.ntfyEnabled {
                    TextField(S.ntfyServer, text: $prefs.ntfyServer)
                    HStack {
                        TextField(S.ntfyTopic, text: $prefs.ntfyTopic)
                        Button(S.ntfyNewTopic) { prefs.ntfyTopic = Ntfy.randomTopic() }
                    }
                    if !Ntfy.isValidTopic(prefs.ntfyTopic) || Ntfy.request(server: prefs.ntfyServer, topic: prefs.ntfyTopic, title: "", message: "") == nil {
                        Text(S.ntfyInvalid).font(.caption).foregroundStyle(.red)
                    }
                    Picker(S.ntfyDelayLabel, selection: $prefs.ntfyDelay) {
                        Text(S.ntfyAtOnce).tag(0.0)
                        Text(S.ntfyAfterMinutes(1)).tag(60.0)
                        Text(S.ntfyAfterMinutes(5)).tag(300.0)
                    }
                    Button(S.ntfyTest) { Ntfy.send(title: "Relay", message: S.ntfyTestMessage) }
                    Text(S.ntfyHelp).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(S.breaksHeader) {
                Toggle(S.breaksToggle, isOn: $prefs.breaksEnabled)
                if prefs.breaksEnabled {
                    LabeledContent(S.breakEveryLabel(Int(prefs.breakEvery))) {
                        Slider(value: $prefs.breakEvery, in: 20...120, step: 5).frame(width: 220)
                    }
                    LabeledContent(S.breakLengthLabel(Int(prefs.breakLength))) {
                        Slider(value: $prefs.breakLength, in: 2...20, step: 1).frame(width: 220)
                    }
                }
            }
            Section(S.shortcutsHeader) {
                Toggle(S.shortcutsEnable, isOn: $prefs.hotkeysEnabled)
                LabeledContent(S.scPanel) { Text("⌃⌥⌘A").monospaced() }
                LabeledContent(S.scWorkspace) { Text("⌃⌥⌘W").monospaced() }
                LabeledContent(S.scFocusPane) { Text("⌘1 … ⌘9").monospaced() }
            }
        }
        .formStyle(.grouped)
    }
}

@MainActor
private struct ClaudeTab: View {
    let app: AppDelegate
    @ObservedObject private var prefs = Prefs.shared
    @State private var installed = HookInstaller.installed

    var body: some View {
        Form {
            Section {
                HStack {
                    Image(systemName: installed ? "checkmark.circle.fill" : "circle.dashed")
                        .foregroundStyle(installed ? .green : .secondary)
                    Text(installed ? S.connected : S.notConnected)
                    Spacer()
                    if installed {
                        Button(S.disconnect) { app.disconnect(); installed = HookInstaller.installed }
                    } else {
                        Button(S.connectClaude) { app.connect(); installed = HookInstaller.installed }
                    }
                }
                Text(S.connectExplain).font(.callout).foregroundStyle(.secondary)
                LabeledContent(S.serverLabel) {
                    Text(app.hookURL).monospaced().textSelection(.enabled)
                }
            }
            Section(S.cardsHeader) {
                Toggle(S.cardsToggle, isOn: $prefs.permissionCards)
                LabeledContent(S.cardTimeoutLabel(Int(prefs.cardTimeout / 60))) {
                    Slider(value: $prefs.cardTimeout, in: 60...540, step: 60).frame(width: 220)
                }
                Text(S.cardsExplain).font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

@MainActor
private struct UsageTab: View {
    @ObservedObject var usage: UsageModel
    @ObservedObject private var prefs = Prefs.shared
    @State private var custom = ""

    var body: some View {
        Form {
            Section(S.limitHeader) {
                Picker(S.limitMode, selection: Binding(
                    get: { prefs.tokenLimit > 0 },
                    set: { manual in
                        prefs.tokenLimit = manual ? max(1_000_000, usage.snapshot.limit ?? 5_000_000) : 0
                        custom = prefs.tokenLimit > 0 ? "\(prefs.tokenLimit)" : ""
                        usage.recompute()
                    })) {
                    Text(S.limitAuto).tag(false)
                    Text(S.limitManual).tag(true)
                }
                .pickerStyle(.radioGroup)
                if prefs.tokenLimit > 0 {
                    TextField(S.tokensPerWindow, text: $custom)
                        .onSubmit {
                            let digits = custom.filter(\.isNumber)
                            if let n = Int(digits), n > 0 { prefs.tokenLimit = n; usage.recompute() }
                        }
                }
                Text(S.limitExplain).font(.callout).foregroundStyle(.secondary)
            }
            Section(S.nowHeader) {
                let snap = usage.snapshot
                LabeledContent(S.currentWindow) { Text(snap.block.map { TokenFormat.short($0.tokens) } ?? "—") }
                LabeledContent(S.limitLabel) { Text(snap.limit.map { TokenFormat.short($0) } ?? "—") }
                LabeledContent(S.todayLabel) { Text(TokenFormat.short(snap.todayTokens)) }
                LabeledContent(S.weekLabel) { Text(TokenFormat.short(snap.weekTokens)) }
                Button(S.refresh) { usage.refresh() }
            }
            Section(S.historyHeader) {
                HistoryChart(days: usage.daily)
                Button(S.exportCSV) { UsageHistory.exportCSV(usage.daily) }
                    .disabled(usage.daily.allSatisfy { $0.tokens == 0 })
            }
        }
        .formStyle(.grouped)
        .onAppear { custom = prefs.tokenLimit > 0 ? "\(prefs.tokenLimit)" : "" }
    }
}

@MainActor
private struct AboutTab: View {
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
            Text("Relay").font(.system(size: 28, weight: .bold))
            Text(S.tagline).foregroundStyle(.secondary)
            Text(S.version(Updater.currentVersion)).font(.callout).foregroundStyle(.secondary)
            if Updater.isConfigured {
                Toggle(S.autoUpdates, isOn: $prefs.autoCheckUpdates).toggleStyle(.checkbox)
                Button(S.checkUpdates) { Updater.checkNow() }
            }
            Link(S.sourceCode, destination: URL(string: "https://github.com/Lightmaster00/relay")!)
            Text(S.license).font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }
}
