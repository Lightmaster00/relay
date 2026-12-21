import Foundation

/// One Claude reply, read from Claude Code's local transcripts (~/.claude/projects/**/*.jsonl).
struct UsageEntry: Equatable {
    let date: Date
    /// Input + output + cache writes. Cache reads are left out: they're cheap and would drown the rest.
    let tokens: Int
    let model: String
}

/// A 5-hour usage window, the way Claude plans count them.
struct UsageBlock: Equatable {
    let start: Date
    var end: Date { start.addingTimeInterval(UsageMath.blockLength) }
    var tokens: Int
    var lastActivity: Date
}

/// Where the current 5-hour window stands.
struct UsageSnapshot: Equatable {
    var block: UsageBlock?
    var limit: Int?
    var limitIsEstimate = true
    var weekTokens = 0
    var todayTokens = 0
    var scannedAt = Date()

    /// 0…1, or nil without a limit.
    var usedFraction: Double? {
        guard let block, let limit, limit > 0 else { return nil }
        return min(1, Double(block.tokens) / Double(limit))
    }
}

enum UsageMath {
    static let blockLength: TimeInterval = 5 * 3600

    /// Groups entries (sorted by date) into 5-hour blocks starting on the hour.
    static func blocks(_ entries: [UsageEntry]) -> [UsageBlock] {
        var result: [UsageBlock] = []
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        for e in entries {
            if var last = result.last, e.date < last.end {
                last.tokens += e.tokens
                last.lastActivity = max(last.lastActivity, e.date)
                result[result.count - 1] = last
            } else {
                let hour = calendar.dateInterval(of: .hour, for: e.date)?.start ?? e.date
                result.append(UsageBlock(start: hour, tokens: e.tokens, lastActivity: e.date))
            }
        }
        return result
    }

    static func snapshot(entries: [UsageEntry], now: Date, customLimit: Int, calendar: Calendar = .current) -> UsageSnapshot {
        let sorted = entries.sorted { $0.date < $1.date }
        let all = blocks(sorted)
        var snap = UsageSnapshot()
        snap.scannedAt = now
        if let last = all.last, now < last.end { snap.block = last }
        if customLimit > 0 {
            snap.limit = customLimit
            snap.limitIsEstimate = false
        } else {
            // Estimate: the busiest finished block so far (at least 1M tokens, to avoid silly 100 %).
            let past = all.filter { $0.end <= now }.map(\.tokens).max() ?? 0
            snap.limit = past >= 1_000_000 ? past : nil
            snap.limitIsEstimate = true
        }
        let weekAgo = now.addingTimeInterval(-7 * 86_400)
        let startOfDay = calendar.startOfDay(for: now)
        for e in sorted {
            if e.date >= weekAgo { snap.weekTokens += e.tokens }
            if e.date >= startOfDay { snap.todayTokens += e.tokens }
        }
        return snap
    }

    /// Positive when you're burning faster than the window allows (in fraction points).
    static func pace(block: UsageBlock, limit: Int, now: Date) -> Double {
        let elapsed = min(1, max(0, now.timeIntervalSince(block.start) / blockLength))
        let used = Double(block.tokens) / Double(max(1, limit))
        return used - elapsed
    }

    /// When the limit will be reached at the current rate (nil if not before the reset).
    static func projectedLimitDate(block: UsageBlock, limit: Int, now: Date) -> Date? {
        let elapsed = now.timeIntervalSince(block.start)
        guard elapsed > 60, block.tokens > 0, block.tokens < limit else { return nil }
        let rate = Double(block.tokens) / elapsed
        let date = now.addingTimeInterval(Double(limit - block.tokens) / rate)
        return date < block.end ? date : nil
    }

    /// Parses one transcript line. Returns the entry and its dedup key.
    static func parse(line: Substring) -> (UsageEntry, String)? {
        guard line.contains("\"usage\""), line.contains("\"assistant\"") else { return nil }
        guard let data = line.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              json["type"] as? String == "assistant",
              let message = json["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any],
              let stamp = json["timestamp"] as? String,
              let date = parseDate(stamp) else { return nil }
        func int(_ k: String) -> Int { (usage[k] as? NSNumber)?.intValue ?? 0 }
        let tokens = int("input_tokens") + int("output_tokens") + int("cache_creation_input_tokens")
        guard tokens > 0 else { return nil }
        let id = (message["id"] as? String ?? UUID().uuidString) + ":" + (json["requestId"] as? String ?? "")
        return (UsageEntry(date: date, tokens: tokens, model: message["model"] as? String ?? ""), id)
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let iso = ISO8601DateFormatter()

    static func parseDate(_ s: String) -> Date? {
        isoFractional.date(from: s) ?? iso.date(from: s)
    }
}

/// Reads new lines of the transcripts incrementally, off the main thread.
final class UsageScanner: @unchecked Sendable {
    private let queue = DispatchQueue(label: "relay.usage", qos: .utility)
    private var offsets: [String: UInt64] = [:]
    private var seen = Set<String>()
    private var entries: [UsageEntry] = []
    private let root: URL

    init(root: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")) {
        self.root = root
    }

    /// Scans, then calls back on the main queue with every entry of the last 8 days.
    func scan(completion: @escaping @Sendable ([UsageEntry]) -> Void) {
        queue.async { [self] in
            let horizon = Date().addingTimeInterval(-8 * 86_400)
            let fm = FileManager.default
            if let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) {
                for case let url as URL in walker where url.pathExtension == "jsonl" {
                    let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                    guard let modified = values?.contentModificationDate, modified >= horizon else { continue }
                    let size = UInt64(values?.fileSize ?? 0)
                    var offset = offsets[url.path] ?? 0
                    if size < offset { offset = 0 }   // rewritten file
                    guard size > offset, let handle = try? FileHandle(forReadingFrom: url) else { continue }
                    defer { try? handle.close() }
                    try? handle.seek(toOffset: offset)
                    guard let data = try? handle.readToEnd(), !data.isEmpty else { continue }
                    // Only consume complete lines; a half-written last line is read next time.
                    guard let lastNewline = data.lastIndex(of: 0x0A) else { continue }
                    let complete = data[data.startIndex...lastNewline]
                    offsets[url.path] = offset + UInt64(complete.count)
                    let text = String(decoding: complete, as: UTF8.self)
                    for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
                        if let (entry, key) = UsageMath.parse(line: line), !seen.contains(key) {
                            seen.insert(key)
                            entries.append(entry)
                        }
                    }
                }
            }
            entries.removeAll { $0.date < horizon }
            let result = entries
            DispatchQueue.main.async { completion(result) }
        }
    }
}

/// Usage shown in the menu bar.
@MainActor
final class UsageModel: ObservableObject {
    @Published private(set) var snapshot = UsageSnapshot()
    /// Tokens of each of the last 30 days.
    @Published private(set) var daily: [DailyUsage] = []
    private let scanner = UsageScanner()
    private var entries: [UsageEntry] = []
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh() {
        scanner.scan { [weak self] entries in
            MainActor.assumeIsolated {
                self?.entries = entries
                self?.recompute()
            }
        }
    }

    func recompute() {
        let now = Date()
        snapshot = UsageMath.snapshot(entries: entries, now: now, customLimit: Prefs.shared.tokenLimit)
        daily = UsageHistory.daily(entries, now: now)
    }
}
