import Foundation

/// Adds (or removes) Relay's HTTP hooks in ~/.claude/settings.json, keeping everything else.
enum HookInstaller {
    static let events = ["SessionStart", "UserPromptSubmit", "PermissionRequest", "Notification", "Stop", "SessionEnd"]

    static var settingsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
    }

    /// Is a hook entry one of Relay's?
    static func isRelayHook(_ hook: Any) -> Bool {
        guard let dict = hook as? [String: Any], let url = dict["url"] as? String else { return false }
        return url.contains(HookServer.path)
    }

    /// Settings without any Relay hook (empty groups and events removed).
    static func removing(from settings: [String: Any]) -> [String: Any] {
        var result = settings
        guard var hooks = settings["hooks"] as? [String: Any] else { return result }
        for (event, value) in hooks {
            guard let groups = value as? [[String: Any]] else { continue }
            let cleaned: [[String: Any]] = groups.compactMap { group in
                var group = group
                let inner = (group["hooks"] as? [Any] ?? []).filter { !isRelayHook($0) }
                if inner.isEmpty { return nil }
                group["hooks"] = inner
                return group
            }
            if cleaned.isEmpty { hooks.removeValue(forKey: event) } else { hooks[event] = cleaned }
        }
        if hooks.isEmpty { result.removeValue(forKey: "hooks") } else { result["hooks"] = hooks }
        return result
    }

    /// Settings with Relay's hooks for every event (replacing older ones).
    static func adding(to settings: [String: Any], url: String, token: String) -> [String: Any] {
        var result = removing(from: settings)
        var hooks = result["hooks"] as? [String: Any] ?? [:]
        for event in events {
            var groups = hooks[event] as? [[String: Any]] ?? []
            let timeout: Int
            switch event {
            case "PermissionRequest": timeout = 600
            case "SessionEnd": timeout = 2
            default: timeout = 5
            }
            let hook: [String: Any] = ["type": "http", "url": url, "headers": ["X-Relay-Token": token], "timeout": timeout]
            groups.append(["hooks": [hook]])
            hooks[event] = groups
        }
        result["hooks"] = hooks
        return result
    }

    static func isInstalled(_ settings: [String: Any]) -> Bool {
        guard let hooks = settings["hooks"] as? [String: Any] else { return false }
        return events.allSatisfy { event in
            (hooks[event] as? [[String: Any]] ?? []).contains { group in
                (group["hooks"] as? [Any] ?? []).contains(where: isRelayHook)
            }
        }
    }

    // MARK: Files

    static func readSettings() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return [:] }
        let data = try Data(contentsOf: settingsURL)
        if data.isEmpty { return [:] }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return json
    }

    static func writeSettings(_ settings: [String: Any]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        // One backup of the user's file, the first time Relay touches it.
        let backup = settingsURL.appendingPathExtension("relay-backup")
        if fm.fileExists(atPath: settingsURL.path) && !fm.fileExists(atPath: backup.path) {
            try fm.copyItem(at: settingsURL, to: backup)
        }
        let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: settingsURL, options: .atomic)
    }

    static var installed: Bool { (try? isInstalled(readSettings())) ?? false }

    static func install(url: String, token: String) throws {
        try writeSettings(adding(to: readSettings(), url: url, token: token))
    }

    static func uninstall() throws {
        try writeSettings(removing(from: readSettings()))
    }
}
