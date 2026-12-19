import Foundation
import Network

/// A minimal HTTP request (enough for Claude Code's hooks).
struct HTTPRequest: Equatable {
    let method: String
    let path: String
    let headers: [String: String]
    let body: Data

    /// Parses a complete request, or returns nil if more bytes are needed.
    static func parse(_ data: Data) -> HTTPRequest? {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let head = String(decoding: data[data.startIndex..<headerEnd.lowerBound], as: UTF8.self)
        var lines = head.components(separatedBy: "\r\n")
        guard !lines.isEmpty else { return nil }
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count >= 2 else { return nil }
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        // A negative or unreadable length used to slice the body backwards and
        // crash the app: such a request is answered as malformed (never POST).
        guard let length = Int(headers["content-length"] ?? "0"), length >= 0 else {
            return HTTPRequest(method: "MALFORMED", path: "", headers: headers, body: Data())
        }
        let bodyStart = headerEnd.upperBound
        guard data.distance(from: bodyStart, to: data.endIndex) >= length else { return nil }
        let body = data[bodyStart..<data.index(bodyStart, offsetBy: length)]
        return HTTPRequest(method: String(requestLine[0]), path: String(requestLine[1]), headers: headers, body: Data(body))
    }

    static func response(status: Int, body: Data) -> Data {
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 403: reason = "Forbidden"
        case 404: reason = "Not Found"
        default: reason = "Bad Request"
        }
        var head = "HTTP/1.1 \(status) \(reason)\r\n"
        head += "Content-Type: application/json\r\n"
        head += "Content-Length: \(body.count)\r\n"
        head += "Connection: close\r\n\r\n"
        return Data(head.utf8) + body
    }
}

/// Listens on 127.0.0.1 for Claude Code's HTTP hooks.
@MainActor
final class HookServer {
    static let path = "/relay/hook"

    private let port: UInt16
    private let token: String
    private var listener: NWListener?
    private let onEvent: ([String: Any], @escaping (Data) -> Void) -> Void
    private(set) var isRunning = false
    private(set) var lastError: String?

    init(port: UInt16, token: String, onEvent: @escaping ([String: Any], @escaping (Data) -> Void) -> Void) {
        self.port = port
        self.token = token
        self.onEvent = onEvent
    }

    var url: String { "http://127.0.0.1:\(port)\(Self.path)" }

    func start() {
        do {
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: port)!)
            let listener = try NWListener(using: parameters)
            listener.newConnectionHandler = { [weak self] connection in
                MainActor.assumeIsolated { self?.accept(connection) }
            }
            listener.stateUpdateHandler = { [weak self] state in
                MainActor.assumeIsolated {
                    switch state {
                    case .ready: self?.isRunning = true
                    case .failed(let error):
                        self?.isRunning = false
                        self?.lastError = error.localizedDescription
                        NSLog("Relay: hook server failed: \(error)")
                    default: break
                    }
                }
            }
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            lastError = error.localizedDescription
            NSLog("Relay: hook server could not start: \(error)")
        }
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: .main)
        receive(connection, buffer: Data())
    }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, complete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                var buffer = buffer
                if let data { buffer.append(data) }
                if let request = HTTPRequest.parse(buffer) {
                    self.route(request, connection)
                } else if complete || error != nil || buffer.count > 4 << 20 {
                    connection.cancel()
                } else {
                    self.receive(connection, buffer: buffer)
                }
            }
        }
    }

    private func route(_ request: HTTPRequest, _ connection: NWConnection) {
        func send(_ status: Int, _ body: Data = Data()) {
            connection.send(content: HTTPRequest.response(status: status, body: body),
                            completion: .contentProcessed { _ in connection.cancel() })
        }
        guard request.method == "POST", request.path == Self.path else { return send(404) }
        guard request.headers["x-relay-token"] == token else { return send(403) }
        guard let json = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else { return send(400) }
        var replied = false
        onEvent(json) { body in
            guard !replied else { return }
            replied = true
            send(200, body)
        }
    }
}
