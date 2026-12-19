import XCTest
@testable import Relay

final class UsageTests: XCTestCase {
    private func date(_ s: String) -> Date { UsageMath.parseDate(s)! }

    func testParseLine() {
        let line = #"{"type":"assistant","timestamp":"2026-12-06T10:15:30.123Z","requestId":"req_1","message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":10,"output_tokens":200,"cache_creation_input_tokens":1000,"cache_read_input_tokens":50000}}}"#
        let parsed = UsageMath.parse(line: Substring(line))
        XCTAssertEqual(parsed?.0.tokens, 1210)
        XCTAssertEqual(parsed?.1, "msg_1:req_1")
        XCTAssertNil(UsageMath.parse(line: #"{"type":"user","message":{"content":"hi"}}"#))
    }

    func testBlocksStartOnTheHourAndLastFiveHours() {
        let entries = [
            UsageEntry(date: date("2026-12-06T09:20:00Z"), tokens: 100, model: ""),
            UsageEntry(date: date("2026-12-06T13:50:00Z"), tokens: 50, model: ""),
            UsageEntry(date: date("2026-12-06T14:05:00Z"), tokens: 7, model: ""),
        ]
        let blocks = UsageMath.blocks(entries)
        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(blocks[0].start, date("2026-12-06T09:00:00Z"))
        XCTAssertEqual(blocks[0].tokens, 150)
        XCTAssertEqual(blocks[1].start, date("2026-12-06T14:00:00Z"))
    }

    func testSnapshotEstimatesLimitFromBusiestPastBlock() {
        let entries = [
            UsageEntry(date: date("2026-12-05T08:10:00Z"), tokens: 4_000_000, model: ""),
            UsageEntry(date: date("2026-12-06T12:10:00Z"), tokens: 1_000_000, model: ""),
        ]
        let snap = UsageMath.snapshot(entries: entries, now: date("2026-12-06T13:00:00Z"), customLimit: 0)
        XCTAssertEqual(snap.block?.tokens, 1_000_000)
        XCTAssertEqual(snap.limit, 4_000_000)
        XCTAssertEqual(snap.usedFraction!, 0.25, accuracy: 0.0001)
        let custom = UsageMath.snapshot(entries: entries, now: date("2026-12-06T13:00:00Z"), customLimit: 2_000_000)
        XCTAssertEqual(custom.usedFraction!, 0.5, accuracy: 0.0001)
        XCTAssertFalse(custom.limitIsEstimate)
    }

    func testPaceAndProjection() {
        let block = UsageBlock(start: date("2026-12-06T10:00:00Z"), tokens: 600, lastActivity: date("2026-12-06T11:00:00Z"))
        let now = date("2026-12-06T11:00:00Z")   // 20 % of the window elapsed
        XCTAssertEqual(UsageMath.pace(block: block, limit: 1000, now: now), 0.4, accuracy: 0.0001)
        // 600 tokens/hour → 400 more in 40 min.
        let at = UsageMath.projectedLimitDate(block: block, limit: 1000, now: now)
        XCTAssertEqual(at!.timeIntervalSince(date("2026-12-06T11:40:00Z")), 0, accuracy: 1)
    }
}

final class HookTests: XCTestCase {
    func testParseHTTPRequest() {
        let body = #"{"hook_event_name":"Stop"}"#
        let raw = "POST /relay/hook HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Relay-Token: abc\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        let request = HTTPRequest.parse(Data(raw.utf8))
        XCTAssertEqual(request?.method, "POST")
        XCTAssertEqual(request?.path, "/relay/hook")
        XCTAssertEqual(request?.headers["x-relay-token"], "abc")
        XCTAssertEqual(request?.body, Data(body.utf8))
        // Incomplete body: wait for more bytes.
        XCTAssertNil(HTTPRequest.parse(Data(raw.utf8.dropLast(3))))
    }

    func testMalformedContentLengthNeverCrashes() {
        for length in ["-5", "abc", "-9223372036854775808"] {
            let raw = "POST /relay/hook HTTP/1.1\r\nContent-Length: \(length)\r\n\r\n{}"
            let request = HTTPRequest.parse(Data(raw.utf8))
            XCTAssertNotNil(request)
            XCTAssertNotEqual(request?.method, "POST")
        }
    }

    func testInstallKeepsOtherHooksAndIsIdempotent() {
        let mine: [String: Any] = ["type": "command", "command": "echo hi"]
        let settings: [String: Any] = ["model": "opus", "hooks": ["Stop": [["hooks": [mine]]]]]
        let once = HookInstaller.adding(to: settings, url: "http://127.0.0.1:1/relay/hook", token: "t")
        let twice = HookInstaller.adding(to: once, url: "http://127.0.0.1:1/relay/hook", token: "t")
        XCTAssertTrue(HookInstaller.isInstalled(twice))
        let stop = (twice["hooks"] as! [String: Any])["Stop"] as! [[String: Any]]
        XCTAssertEqual(stop.count, 2)   // the user's hook + Relay's, not duplicated
        XCTAssertEqual(twice["model"] as? String, "opus")

        let removed = HookInstaller.removing(from: twice)
        XCTAssertFalse(HookInstaller.isInstalled(removed))
        let left = (removed["hooks"] as! [String: Any])
        XCTAssertEqual(left.keys.sorted(), ["Stop"])
        XCTAssertNil(HookInstaller.removing(from: HookInstaller.adding(to: [:], url: "x/relay/hook", token: "t"))["hooks"])
    }

    func testStateMachine() {
        XCTAssertEqual(AgentState.next(.idle, event: "UserPromptSubmit", notificationType: nil), .working)
        XCTAssertEqual(AgentState.next(.working, event: "PermissionRequest", notificationType: nil), .needsYou)
        XCTAssertEqual(AgentState.next(.working, event: "Stop", notificationType: nil), .finished)
        XCTAssertEqual(AgentState.next(.finished, event: "Notification", notificationType: "idle_prompt"), .finished)
        XCTAssertEqual(AgentState.next(.working, event: "Notification", notificationType: "permission_prompt"), .needsYou)
        XCTAssertEqual(AgentState.next(.working, event: "Notification", notificationType: "auth_success"), .working)
    }

    func testPermissionAnswers() throws {
        let allow = try JSONSerialization.jsonObject(with: PermissionAnswer.allow.body(suggestions: [])) as! [String: Any]
        let output = allow["hookSpecificOutput"] as! [String: Any]
        XCTAssertEqual(output["hookEventName"] as? String, "PermissionRequest")
        XCTAssertEqual((output["decision"] as! [String: Any])["behavior"] as? String, "allow")
        XCTAssertTrue(PermissionAnswer.terminal.body(suggestions: []).isEmpty)
        let always = try JSONSerialization.jsonObject(with: PermissionAnswer.allowAlways.body(suggestions: [["type": "addRules"]])) as! [String: Any]
        let decision = (always["hookSpecificOutput"] as! [String: Any])["decision"] as! [String: Any]
        XCTAssertNotNil(decision["updatedPermissions"])
    }
}

final class BreakTests: XCTestCase {
    func testActivityAndRest() {
        var clock = BreakClock()
        for _ in 0..<200 { clock.tick(elapsed: 15, idleFor: 5) }   // 50 min of work
        XCTAssertTrue(clock.isDue(every: 50, now: Date()))
        clock.tick(elapsed: 15, idleFor: 300)                       // 5 min away = a break
        XCTAssertEqual(clock.activeSeconds, 0)
        clock.activeSeconds = 4000
        clock.snoozedUntil = Date().addingTimeInterval(60)
        XCTAssertFalse(clock.isDue(every: 50, now: Date()))
    }
}

@MainActor
final class UpdaterTests: XCTestCase {
    func testVersionComparison() {
        XCTAssertTrue(Updater.isNewer("1.0.1", than: "1.0.0"))
        XCTAssertFalse(Updater.isNewer("1.0.0", than: "1.0.0"))
    }
}
