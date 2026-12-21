import AppKit
import Foundation

enum AgentState: String, Codable {
    case idle, working, needsYou, finished

    var title: String {
        switch self {
        case .idle: return S.stateIdle
        case .working: return S.stateWorking
        case .needsYou: return S.stateNeedsYou
        case .finished: return S.stateFinished
        }
    }

    var symbol: String {
        switch self {
        case .idle: return "circle"
        case .working: return "circle.dotted.circle"
        case .needsYou: return "exclamationmark.circle.fill"
        case .finished: return "checkmark.circle.fill"
        }
    }

    /// Next state after a Claude Code hook event.
    static func next(_ current: AgentState, event: String, notificationType: String?) -> AgentState {
        switch event {
        case "SessionStart": return .idle
        case "UserPromptSubmit": return .working
        case "PermissionRequest": return .needsYou
        case "Stop": return .finished
        case "Notification":
            switch notificationType ?? "" {
            case "permission_prompt", "idle_prompt", "agent_needs_input", "elicitation_dialog", "elicitation_url_dialog":
                return current == .finished && notificationType == "idle_prompt" ? .finished : .needsYou
            default: return current
            }
        default: return current
        }
    }
}

/// A question Claude Code asked: "may I run this?"
struct PermissionRequest: Identifiable {
    let id = UUID()
    let sessionID: String
    let project: String
    let tool: String
    let summary: String
    /// Rules Claude Code suggests for "always allow" (sent back as they came).
    let suggestions: [Any]

    /// Short text of what the tool will do.
    static func summary(tool: String, input: [String: Any]) -> String {
        for key in ["command", "file_path", "path", "url", "pattern", "query", "description", "prompt"] {
            if let v = input[key] as? String, !v.isEmpty { return v }
        }
        if let data = try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys]),
           let s = String(data: data, encoding: .utf8) {
            return s
        }
        return tool
    }
}

enum PermissionAnswer {
    case allow, allowAlways, deny, terminal

    /// HTTP response body for the PermissionRequest hook.
    func body(suggestions: [Any]) -> Data {
        let decision: [String: Any]
        switch self {
        case .allow:
            decision = ["behavior": "allow"]
        case .allowAlways:
            decision = suggestions.isEmpty ? ["behavior": "allow"]
                : ["behavior": "allow", "updatedPermissions": suggestions]
        case .deny:
            decision = ["behavior": "deny", "message": "Denied from Relay."]
        case .terminal:
            return Data()   // no decision: Claude Code asks in the terminal as usual
        }
        let json: [String: Any] = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": decision]]
        return (try? JSONSerialization.data(withJSONObject: json)) ?? Data()
    }
}

struct AgentSession: Identifiable, Equatable {
    let id: String
    var cwd: String
    var state: AgentState
    var firstPrompt: String?
    var lastPrompt: String?
    var lastMessage: String?
    var updatedAt: Date
    var startedAt: Date

    var project: String { (cwd as NSString).lastPathComponent }

    /// Named after what it's doing.
    var title: String {
        let p = (lastPrompt ?? firstPrompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return project }
        let line = p.split(separator: "\n").first.map(String.init) ?? p
        return line.count > 70 ? String(line.prefix(69)) + "…" : line
    }
}

/// Every Claude Code session Relay has heard about, and the questions waiting for an answer.
@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var sessions: [AgentSession] = []
    @Published private(set) var pending: [PermissionRequest] = []

    private var replies: [UUID: (PermissionAnswer) -> Void] = [:]
    private let prefs = Prefs.shared

    var needsYouCount: Int { sessions.filter { $0.state == .needsYou }.count }

    /// Handles one hook event; `reply` sends the HTTP response (may be delayed for permissions).
    func handle(_ json: [String: Any], reply: @escaping (Data) -> Void) {
        let event = json["hook_event_name"] as? String ?? ""
        let id = json["session_id"] as? String ?? "unknown"
        let cwd = json["cwd"] as? String ?? NSHomeDirectory()
        let now = Date()

        var session = sessions.first { $0.id == id }
            ?? AgentSession(id: id, cwd: cwd, state: .idle, updatedAt: now, startedAt: now)
        let before = session.state
        session.cwd = cwd
        session.updatedAt = now
        session.state = AgentState.next(session.state, event: event, notificationType: json["notification_type"] as? String)

        switch event {
        case "UserPromptSubmit":
            let prompt = json["prompt"] as? String
            if session.firstPrompt == nil { session.firstPrompt = prompt }
            session.lastPrompt = prompt
        case "Stop":
            session.lastMessage = json["last_assistant_message"] as? String
        case "Notification":
            if let message = json["message"] as? String { session.lastMessage = message }
        default:
            break
        }

        if event == "SessionEnd" {
            sessions.removeAll { $0.id == id }
            dropPending(for: id)
            reply(Data())
            return
        }
        upsert(session)

        if session.state != before {
            if session.state == .finished && prefs.notifyFinished {
                Notifier.post(title: S.notifFinished(session.project), body: session.lastMessage ?? session.title, id: "done-\(id)")
            }
            if session.state == .needsYou && prefs.ntfyEnabled { tellPhone(about: session) }
        }

        guard event == "PermissionRequest" else {
            if event == "UserPromptSubmit" || event == "Stop" { dropPending(for: id) }
            reply(Data())
            return
        }

        let tool = json["tool_name"] as? String ?? "Tool"
        // These tools need the user's actual answer (a choice or a plan): leave them to the terminal.
        guard prefs.permissionCards, tool != "AskUserQuestion", tool != "ExitPlanMode" else {
            reply(Data())
            return
        }
        let input = json["tool_input"] as? [String: Any] ?? [:]
        let request = PermissionRequest(sessionID: id, project: session.project, tool: tool,
                                        summary: PermissionRequest.summary(tool: tool, input: input),
                                        suggestions: json["permission_suggestions"] as? [Any] ?? [])
        pending.append(request)
        replies[request.id] = { answer in reply(answer.body(suggestions: request.suggestions)) }
        if prefs.notifyNeedsYou {
            Notifier.post(title: S.notifNeedsYou(session.project), body: "\(tool): \(request.summary)", id: "perm-\(request.id)")
        }
        let timeout = prefs.cardTimeout
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
            self?.answer(request.id, .terminal)
        }
    }

    /// Tells the phone (ntfy) if the agent is still waiting after the chosen delay, so an answer
    /// given at the desk in time sends nothing.
    private func tellPhone(about session: AgentSession) {
        let id = session.id, since = session.updatedAt, project = session.project
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, prefs.ntfyDelay)) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let now = self.sessions.first(where: { $0.id == id }),
                      now.state == .needsYou, now.updatedAt == since else { return }
                Ntfy.send(title: S.ntfyTitle(project), message: S.ntfyMessage)
            }
        }
    }

    func answer(_ requestID: UUID, _ answer: PermissionAnswer) {
        guard let reply = replies.removeValue(forKey: requestID),
              let index = pending.firstIndex(where: { $0.id == requestID }) else { return }
        let request = pending.remove(at: index)
        reply(answer)
        if answer != .terminal, let i = sessions.firstIndex(where: { $0.id == request.sessionID }) {
            sessions[i].state = answer == .deny ? .needsYou : .working
            sessions[i].updatedAt = Date()
        }
    }

    func remove(_ id: String) {
        sessions.removeAll { $0.id == id }
        dropPending(for: id)
    }

    /// Forgets finished or idle sessions that have been quiet for a long time.
    func prune(olderThan age: TimeInterval = 12 * 3600) {
        let limit = Date().addingTimeInterval(-age)
        sessions.removeAll { $0.updatedAt < limit && $0.state != .working }
    }

    private func dropPending(for sessionID: String) {
        for request in pending where request.sessionID == sessionID {
            answer(request.id, .terminal)
        }
    }

    private func upsert(_ session: AgentSession) {
        if let i = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[i] = session
        } else {
            sessions.append(session)
        }
        sessions.sort { order($0.state) == order($1.state) ? $0.updatedAt > $1.updatedAt : order($0.state) < order($1.state) }
    }

    private func order(_ s: AgentState) -> Int {
        switch s {
        case .needsYou: return 0
        case .working: return 1
        case .finished: return 2
        case .idle: return 3
        }
    }
}
