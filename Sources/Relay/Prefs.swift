import Foundation

enum PrefKey {
    static let skippedVersion = "skippedVersion"
}

/// What a workspace pane runs.
enum AgentKind: String, CaseIterable, Codable, Identifiable {
    case claude, codex, shell
    var id: String { rawValue }

    var name: String {
        switch self {
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        case .shell: return S.shell
        }
    }

    /// Command typed in the login shell (nil: just the shell).
    var command: String? {
        switch self {
        case .claude: return "claude"
        case .codex: return "codex"
        case .shell: return nil
        }
    }

    var symbol: String {
        switch self {
        case .claude: return "asterisk"
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .shell: return "terminal"
        }
    }
}

struct SavedPane: Codable, Equatable {
    var agent: AgentKind
    var directory: String
}

@MainActor
final class Prefs: ObservableObject {
    static let shared = Prefs()

    private let d = UserDefaults.standard

    @Published var showPercentInMenuBar: Bool { didSet { d.set(showPercentInMenuBar, forKey: "showPercent") } }
    @Published var permissionCards: Bool { didSet { d.set(permissionCards, forKey: "permissionCards") } }
    /// Seconds before an unanswered card hands the question back to the terminal.
    @Published var cardTimeout: Double { didSet { d.set(cardTimeout, forKey: "cardTimeout") } }
    @Published var notifyFinished: Bool { didSet { d.set(notifyFinished, forKey: "notifyFinished") } }
    @Published var notifyNeedsYou: Bool { didSet { d.set(notifyNeedsYou, forKey: "notifyNeedsYou") } }
    /// Tokens per 5-hour session; 0 = estimate from your busiest past session.
    @Published var tokenLimit: Int { didSet { d.set(tokenLimit, forKey: "tokenLimit") } }
    @Published var breaksEnabled: Bool { didSet { d.set(breaksEnabled, forKey: "breaksEnabled") } }
    @Published var breakEvery: Double { didSet { d.set(breakEvery, forKey: "breakEvery") } }      // minutes
    @Published var breakLength: Double { didSet { d.set(breakLength, forKey: "breakLength") } }   // minutes
    @Published var hotkeysEnabled: Bool { didSet { d.set(hotkeysEnabled, forKey: "hotkeysEnabled") } }
    @Published var autoCheckUpdates: Bool { didSet { d.set(autoCheckUpdates, forKey: "autoCheckUpdates") } }
    @Published var onboarded: Bool { didSet { d.set(onboarded, forKey: "onboarded") } }
    /// Phone notifications through ntfy when an agent waits for you.
    @Published var ntfyEnabled: Bool { didSet { d.set(ntfyEnabled, forKey: "ntfyEnabled") } }
    @Published var ntfyServer: String { didSet { d.set(ntfyServer, forKey: "ntfyServer") } }
    @Published var ntfyTopic: String { didSet { d.set(ntfyTopic, forKey: "ntfyTopic") } }
    /// Seconds an agent must have been waiting before the phone is told (0: at once).
    @Published var ntfyDelay: Double { didSet { d.set(ntfyDelay, forKey: "ntfyDelay") } }
    @Published var panes: [SavedPane] {
        didSet { if let data = try? JSONEncoder().encode(panes) { d.set(data, forKey: "panes") } }
    }

    /// Local port of the hook server, and the secret Claude Code sends with each event.
    let hookPort: UInt16
    let hookToken: String

    private init() {
        let d = UserDefaults.standard
        func bool(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }

        showPercentInMenuBar = bool("showPercent", true)
        permissionCards = bool("permissionCards", true)
        cardTimeout = d.object(forKey: "cardTimeout") as? Double ?? 300
        notifyFinished = bool("notifyFinished", true)
        notifyNeedsYou = bool("notifyNeedsYou", true)
        tokenLimit = d.object(forKey: "tokenLimit") as? Int ?? 0
        breaksEnabled = bool("breaksEnabled", true)
        breakEvery = d.object(forKey: "breakEvery") as? Double ?? 50
        breakLength = d.object(forKey: "breakLength") as? Double ?? 5
        hotkeysEnabled = bool("hotkeysEnabled", true)
        autoCheckUpdates = bool("autoCheckUpdates", true)
        onboarded = bool("onboarded", false)
        ntfyEnabled = bool("ntfyEnabled", false)
        ntfyServer = d.string(forKey: "ntfyServer") ?? "https://ntfy.sh"
        if let topic = d.string(forKey: "ntfyTopic"), !topic.isEmpty {
            ntfyTopic = topic
        } else {
            let topic = Ntfy.randomTopic()
            ntfyTopic = topic
            d.set(topic, forKey: "ntfyTopic")
        }
        ntfyDelay = d.object(forKey: "ntfyDelay") as? Double ?? 60
        if let data = d.data(forKey: "panes"), let saved = try? JSONDecoder().decode([SavedPane].self, from: data) {
            panes = saved
        } else {
            panes = []
        }

        let port = d.object(forKey: "hookPort") as? Int ?? 47_823
        hookPort = UInt16(clamping: port)
        if let token = d.string(forKey: "hookToken"), !token.isEmpty {
            hookToken = token
        } else {
            let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            d.set(token, forKey: "hookToken")
            hookToken = token
        }
    }
}
