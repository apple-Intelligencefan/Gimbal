import Foundation

/// What Claude Code used. `packaging/ai-usage.pl` finds it out, on this Mac or on the computer your chats run on.
struct AIUsage: Equatable {
    struct Limit: Equatable, Identifiable {
        /// "five", "week" or "week:" and the name of a model.
        var id: String
        var percent: Double
        var reset: Date?
        var title: String {
            if id == "five" { return "5 Hours" }
            return id == "week" ? "Week" : "Week, " + id.dropFirst(5)
        }
    }

    struct Chat: Equatable, Identifiable {
        enum State: String { case busy, idle, off }
        var id: Int
        var state: State
        var tokens: Int
        var last: Date?
        var name: String
    }

    var limits: [Limit] = []
    var five = 0, today = 0, week = 0, life = 0
    var since: Date?
    var chats: [Chat] = []

    var fiveHours: Limit? { limits.first { $0.id == "five" } }
    var wholeWeek: Limit? { limits.first { $0.id == "week" } }
    var working: Int { chats.filter { $0.state == .busy }.count }
    var open: Int { chats.filter { $0.state != .off }.count }

    /// nil when the answer is not from Gimbal's own script.
    static func read(_ text: String) -> AIUsage? {
        var out = AIUsage(), known = false
        func date(_ text: Substring) -> Date? { Double(text).flatMap { $0 > 0 ? Date(timeIntervalSince1970: $0) : nil } }
        for line in text.split(separator: "\n") {
            let cells = line.split(separator: "\t", omittingEmptySubsequences: false)
            switch (cells[0], cells.count) {
            case ("limit", 4...):
                if let percent = Double(cells[2]) { out.limits.append(Limit(id: String(cells[1]), percent: min(100, max(0, percent)), reset: date(cells[3]))) }
            case ("tokens", 3...):
                guard let n = Int(cells[2]) else { continue }
                known = true
                switch cells[1] {
                case "five": out.five = n
                case "today": out.today = n
                case "week": out.week = n
                case "life": out.life = n
                default: break
                }
            case ("since", 2...): out.since = date(cells[1])
            case ("chat", 5...):
                out.chats.append(Chat(
                    id: out.chats.count, state: Chat.State(rawValue: String(cells[1])) ?? .off, tokens: Int(cells[2]) ?? 0,
                    last: date(cells[3]), name: String(cells[4])))
            default: break
            }
        }
        return known ? out : nil
    }

    /// user@computer, and nothing that ssh could read as an option.
    static func goodHost(_ host: String) -> Bool {
        host.range(of: "^[A-Za-z0-9._]+@[A-Za-z0-9][A-Za-z0-9.-]*$", options: .regularExpression) != nil
    }

    /// "4h 57m", "2d 3h", or "Now".
    static func wait(_ until: Date, _ now: Date = Date()) -> String {
        let minutes = Int((until.timeIntervalSince(now) / 60).rounded(.up))
        if minutes <= 0 { return "Now" }
        if minutes < 60 { return "\(minutes)m" }
        if minutes < 1440 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes / 1440)d \(minutes % 1440 / 60)h"
    }

    static var demo: AIUsage {
        let now = Date()
        return AIUsage(
            limits: [Limit(id: "five", percent: 38, reset: now.addingTimeInterval(9400)), Limit(id: "week", percent: 61, reset: now.addingTimeInterval(190_000))],
            five: 412_000, today: 1_900_000, week: 14_300_000, life: 96_200_000, since: now.addingTimeInterval(-90 * 86400),
            chats: [
                Chat(id: 0, state: .busy, tokens: 2_100_000, last: now, name: "Rocket Website"),
                Chat(id: 1, state: .busy, tokens: 640_000, last: now, name: "Fix The Printer Script"),
                Chat(id: 2, state: .idle, tokens: 1_200_000, last: now.addingTimeInterval(-4000), name: "Homework Planner"),
                Chat(id: 3, state: .off, tokens: 88_000, last: now.addingTimeInterval(-90_000), name: "Python Questions"),
                Chat(id: 4, state: .off, tokens: 230_000, last: now.addingTimeInterval(-190_000), name: "Garden Lights"),
            ])
    }
}
