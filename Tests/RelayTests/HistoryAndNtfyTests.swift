import XCTest
@testable import Relay

final class HistoryAndNtfyTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }
    private func date(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: s)!
    }

    func testThirtyDaysWithEmptyOnesAndModels() {
        let now = date("2026-12-21T15:00:00Z")
        let entries = [
            UsageEntry(date: date("2026-12-21T09:00:00Z"), tokens: 1000, model: "claude-opus"),
            UsageEntry(date: date("2026-12-21T10:00:00Z"), tokens: 500, model: "claude-sonnet"),
            UsageEntry(date: date("2026-12-20T22:30:00Z"), tokens: 200, model: "claude-opus"),   // 23:30 in Paris: the 20th
            UsageEntry(date: date("2026-11-01T10:00:00Z"), tokens: 9999, model: "claude-opus"),  // too old
        ]
        let days = UsageHistory.daily(entries, now: now, calendar: calendar)
        XCTAssertEqual(days.count, 30)
        XCTAssertEqual(days.last?.tokens, 1500)
        XCTAssertEqual(days.last?.byModel, ["claude-opus": 1000, "claude-sonnet": 500])
        XCTAssertEqual(days[28].tokens, 200)
        XCTAssertEqual(days.dropLast(2).map(\.tokens).reduce(0, +), 0)
        XCTAssertEqual(days.first?.day, calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now)))
    }

    func testCSVHasOneLinePerDayAndAColumnPerModel() {
        let now = date("2026-12-21T15:00:00Z")
        let days = UsageHistory.daily([
            UsageEntry(date: date("2026-12-21T09:00:00Z"), tokens: 1000, model: "claude-opus"),
            UsageEntry(date: date("2026-12-21T10:00:00Z"), tokens: 3000, model: "=cmd|calc"),
        ], now: now, days: 2, calendar: calendar)
        let lines = UsageHistory.csv(days, calendar: calendar).split(separator: "\n")
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(lines[0], "date,tokens,'=cmd|calc,claude-opus")
        XCTAssertEqual(lines[1], "2026-12-20,0,0,0")
        XCTAssertEqual(lines[2], "2026-12-21,4000,3000,1000")
    }

    func testNtfyRequest() throws {
        let r = try XCTUnwrap(Ntfy.request(server: "https://ntfy.sh/", topic: "relay-abc", title: "Projet attend", message: "Hello"))
        XCTAssertEqual(r.url?.absoluteString, "https://ntfy.sh/relay-abc")
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Title"), "Projet attend")
        XCTAssertEqual(String(data: r.httpBody ?? Data(), encoding: .utf8), "Hello")
        // A title with accents is sent encoded.
        let accented = try XCTUnwrap(Ntfy.request(server: "", topic: "t", title: "Réponse", message: "x"))
        XCTAssertEqual(accented.url?.host, "ntfy.sh")
        XCTAssertTrue(accented.value(forHTTPHeaderField: "Title")?.hasPrefix("=?UTF-8?B?") == true)
        // Own server under a path, plain http only on the local network.
        XCTAssertEqual(Ntfy.request(server: "https://example.org/ntfy", topic: "t", title: "", message: "")?.url?.absoluteString, "https://example.org/ntfy/t")
        XCTAssertNotNil(Ntfy.request(server: "http://192.168.1.20:8080", topic: "t", title: "", message: ""))
        XCTAssertNil(Ntfy.request(server: "http://ntfy.example.org", topic: "t", title: "", message: ""))
        XCTAssertNil(Ntfy.request(server: "https://ntfy.sh", topic: "a/b", title: "", message: ""))
    }

    func testTopics() {
        XCTAssertTrue(Ntfy.isValidTopic(Ntfy.randomTopic()))
        XCTAssertNotEqual(Ntfy.randomTopic(), Ntfy.randomTopic())
        XCTAssertFalse(Ntfy.isValidTopic(""))
        XCTAssertFalse(Ntfy.isValidTopic("hé"))
        XCTAssertFalse(Ntfy.isValidTopic("a b"))
    }
}
