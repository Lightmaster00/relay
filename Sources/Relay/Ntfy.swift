import Foundation

/// Sends a notification to the phone through ntfy (ntfy.sh or your own server): install the ntfy app
/// and subscribe to the same topic. Only the project's name goes out, never a command or a prompt.
enum Ntfy {
    /// A topic is a secret name: letters, digits, - and _ only.
    static func isValidTopic(_ topic: String) -> Bool {
        (1...64).contains(topic.count) && topic.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    /// A random topic, hard to guess.
    static func randomTopic() -> String {
        "relay-" + String((0..<20).map { _ in "abcdefghijkmnpqrstuvwxyz23456789".randomElement()! })
    }

    /// The request, or nil when the server or topic is not usable. Plain http is only allowed to this Mac or the local network.
    static func request(server: String, topic: String, title: String, message: String) -> URLRequest? {
        let trimmed = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidTopic(topic), var components = URLComponents(string: trimmed.isEmpty ? "https://ntfy.sh" : trimmed),
              let scheme = components.scheme?.lowercased(), let host = components.host?.lowercased(), !host.isEmpty else { return nil }
        let local = host == "localhost" || host.hasSuffix(".local") || host.hasPrefix("192.168.") || host.hasPrefix("10.") || host == "127.0.0.1"
        guard scheme == "https" || (scheme == "http" && local) else { return nil }
        components.path = (components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path) + "/" + topic
        components.query = nil
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpBody = Data(message.prefix(500).utf8)
        // Header values must stay on one line; non-ASCII titles go through ntfy's RFC 2047 support.
        let oneLine = title.replacingOccurrences(of: "\n", with: " ").prefix(120)
        request.setValue(oneLine.allSatisfy(\.isASCII) ? String(oneLine) : "=?UTF-8?B?\(Data(oneLine.utf8).base64EncodedString())?=", forHTTPHeaderField: "Title")
        request.setValue("robot", forHTTPHeaderField: "Tags")
        request.setValue("high", forHTTPHeaderField: "Priority")
        return request
    }

    @MainActor
    static func send(title: String, message: String) {
        let prefs = Prefs.shared
        guard prefs.ntfyEnabled, let request = request(server: prefs.ntfyServer, topic: prefs.ntfyTopic, title: title, message: message) else { return }
        URLSession.shared.dataTask(with: request) { _, _, error in
            if let error { NSLog("Relay: ntfy: \(error.localizedDescription)") }
        }.resume()
    }
}
