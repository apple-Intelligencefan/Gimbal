import SwiftUI

/// Both limits with their next reset, the tokens, and the chats that run now.
struct AICard: View {
    @ObservedObject private var probe = Probe.shared
    @ObservedObject private var theme = Theme.shared
    let size: GadgetSize

    var body: some View {
        TimelineView(.everyMinute) { time in
            Group {
                if let ai = probe.ai { full(ai, time.date) } else { nothing }
            }
        }
        .modifier(Looks(gadget: .claude))
    }

    private var nothing: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHead(gadget: .claude)
            Text(probe.aiLooked ? "Claude Code was not found. Say where your chats run in the settings of Desktop Widgets." : "Counting…").quiet(11)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func full(_ ai: AIUsage, _ now: Date) -> some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 6) {
                CardHead(gadget: .claude, end: ai.working > 0 ? "\(ai.working) Busy" : "")
                Spacer(minLength: 0)
                limit("5 Hours", ai.fiveHours, now)
                limit("Week", ai.wholeWeek, now)
            }
        case .medium:
            VStack(alignment: .leading, spacing: 8) {
                CardHead(gadget: .claude, end: running(ai))
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) { limits(ai, now) }
                    numbers(ai).frame(width: 104)
                }
                Spacer(minLength: 0)
            }
        case .large:
            VStack(alignment: .leading, spacing: 9) {
                CardHead(gadget: .claude, end: running(ai))
                limits(ai, now)
                HStack(spacing: 0) {
                    big("5 Hours", ai.five)
                    big("Today", ai.today)
                    big("Week", ai.week)
                    big("Lifetime", ai.life)
                }
                .help(ai.since.map { "Counted since \($0.formatted(date: .long, time: .omitted)). Text that Claude reads again from its memory is not counted." } ?? "")
                VStack(spacing: 6) { ForEach(ai.chats.prefix(5)) { chat($0) } }
                Spacer(minLength: 0)
            }
        }
    }

    private func running(_ ai: AIUsage) -> String { ai.working > 0 ? "\(ai.working) Busy, \(ai.open) Open" : "\(ai.open) Open" }

    @ViewBuilder private func limits(_ ai: AIUsage, _ now: Date) -> some View {
        limit("5 Hour Limit", ai.fiveHours, now)
        limit("Weekly Limit", ai.wholeWeek, now)
        if size == .large, let model = ai.limits.first(where: { $0.id.hasPrefix("week:") }) { limit(model.title, model, now) }
    }

    private func limit(_ title: String, _ limit: AIUsage.Limit?, _ now: Date) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(title).loud(size == .small ? 11 : 12)
                Spacer(minLength: 2)
                Text(limit.map { "\(Int($0.percent.rounded()))%" } ?? "–").font(.system(size: size == .small ? 12 : 13, weight: .bold).monospacedDigit()).foregroundColor(theme.hot)
            }
            DotBar(value: (limit?.percent ?? 0) / 100, count: size == .small ? 20 : 26)
            Text(reset(limit, now)).quiet(size == .small ? 9.5 : 10).lineLimit(1).minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }

    private func reset(_ limit: AIUsage.Limit?, _ now: Date) -> String {
        guard let limit = limit else { return "Not Known Yet" }
        guard let date = limit.reset, date > now else { return "Starts With Your Next Message" }
        let clock = Clock.time(date, long: Live.shared.choices.twentyFourHours)
        if size == .small { return "Resets In \(AIUsage.wait(date, now))" }
        let day = Calendar.current.isDate(date, inSameDayAs: now) ? "" : date.formatted(.dateTime.weekday(.abbreviated)) + " "
        return "Resets \(day)\(clock), In \(AIUsage.wait(date, now))"
    }

    private func numbers(_ ai: AIUsage) -> some View {
        VStack(spacing: 5) {
            line("5 Hours", ai.five)
            line("Today", ai.today)
            line("Week", ai.week)
            line("Lifetime", ai.life)
        }
    }

    private func line(_ title: String, _ n: Int) -> some View {
        HStack {
            Text(title).quiet(10.5)
            Spacer(minLength: 2)
            Text(Glance.short(n)).loud(11.5, .bold)
        }
    }

    private func big(_ title: String, _ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(Glance.short(n)).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(Ink.sand).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).quiet(10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chat(_ chat: AIUsage.Chat) -> some View {
        HStack(spacing: 7) {
            Circle().fill(chat.state == .busy ? theme.hot : chat.state == .idle ? Ink.sand.opacity(0.6) : Color.white.opacity(0.15)).frame(width: 6, height: 6)
            Text(chat.name).loud(11.5).lineLimit(1)
            Spacer(minLength: 4)
            Text(Glance.short(chat.tokens)).quiet(11)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(chat.name), \(chat.state == .busy ? "busy" : chat.state == .idle ? "open" : "closed"), \(chat.tokens) tokens")
    }
}
