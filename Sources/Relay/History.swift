import AppKit
import Charts
import SwiftUI
import UniformTypeIdentifiers

/// Tokens of one day, by model.
struct DailyUsage: Equatable, Identifiable {
    let day: Date
    var tokens: Int
    var byModel: [String: Int]
    var id: Date { day }
}

enum UsageHistory {
    static let days = 30

    /// The last `days` days up to today, oldest first, days without use included (0).
    static func daily(_ entries: [UsageEntry], now: Date, days: Int = days, calendar: Calendar = .current) -> [DailyUsage] {
        let today = calendar.startOfDay(for: now)
        guard let first = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return [] }
        var list: [DailyUsage] = (0..<days).compactMap { i in
            calendar.date(byAdding: .day, value: i, to: first).map { DailyUsage(day: $0, tokens: 0, byModel: [:]) }
        }
        for e in entries where e.date >= first && e.date <= now {
            let day = calendar.startOfDay(for: e.date)
            guard let i = calendar.dateComponents([.day], from: first, to: day).day, list.indices.contains(i) else { continue }
            list[i].tokens += e.tokens
            list[i].byModel[e.model.isEmpty ? "?" : e.model, default: 0] += e.tokens
        }
        return list
    }

    /// One line per day: date, total, then one column per model (most used first). Opens in Numbers or Excel.
    static func csv(_ days: [DailyUsage], calendar: Calendar = .current) -> String {
        var totals: [String: Int] = [:]
        for d in days { for (m, t) in d.byModel { totals[m, default: 0] += t } }
        let models = totals.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
        func field(_ s: String) -> String {
            let safe = s.first.map { "=+-@\t\r".contains($0) } == true ? "'\(s)" : s
            return safe.contains(where: { ",\"\n\r".contains($0) }) ? "\"\(safe.replacingOccurrences(of: "\"", with: "\"\""))\"" : safe
        }
        var lines = [(["date", "tokens"] + models).map(field).joined(separator: ",")]
        for d in days {
            let c = calendar.dateComponents([.year, .month, .day], from: d.day)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            lines.append(([date, "\(d.tokens)"] + models.map { "\(d.byModel[$0] ?? 0)" }).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    @MainActor
    static func exportCSV(_ days: [DailyUsage]) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Relay-usage.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? csv(days).write(to: url, atomically: true, encoding: .utf8)
    }
}

/// Tokens per day over the last 30 days, with the busiest day and the average.
struct HistoryChart: View {
    let days: [DailyUsage]

    var body: some View {
        let used = days.filter { $0.tokens > 0 }
        let average = used.isEmpty ? 0 : used.map(\.tokens).reduce(0, +) / used.count
        VStack(alignment: .leading, spacing: 8) {
            Chart(days) { d in
                BarMark(x: .value(S.dayLabel, d.day, unit: .day), y: .value(S.tokens, d.tokens))
                    .foregroundStyle(Color.accentColor.gradient)
                if average > 0 {
                    RuleMark(y: .value(S.averageLabel, average))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary)
                }
            }
            .chartYAxis { AxisMarks { v in AxisValueLabel { Text(TokenFormat.short(v.as(Int.self) ?? 0)) } } }
            .frame(height: 160)
            HStack {
                Text(S.averageDay(TokenFormat.short(average)))
                Spacer()
                if let busiest = days.max(by: { $0.tokens < $1.tokens }), busiest.tokens > 0 {
                    Text(S.busiestDay(busiest.day.formatted(date: .abbreviated, time: .omitted), TokenFormat.short(busiest.tokens)))
                }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }
}
