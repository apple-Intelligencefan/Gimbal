import SwiftUI

/// The small line at the top of a card.
struct CardHead: View {
    @ObservedObject private var theme = Theme.shared
    let gadget: Gadget
    var end = ""

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: gadget.symbol).font(.system(size: 11, weight: .bold)).foregroundColor(theme.hot)
            Text(gadget.title).quiet(11).lineLimit(1)
            Spacer(minLength: 2)
            if !end.isEmpty { Text(end).quiet(11).lineLimit(1) }
        }
    }
}

struct ClockCard: View {
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        TimelineView(.everyMinute) { time in
            Canvas { context, size in
                let r = min(size.width, size.height) / 2
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                func at(_ turn: Double, _ far: CGFloat) -> CGPoint {
                    let a = turn * 2 * Double.pi - Double.pi / 2
                    return CGPoint(x: middle.x + CGFloat(cos(a)) * far, y: middle.y + CGFloat(sin(a)) * far)
                }
                let c = Calendar.current.dateComponents([.hour, .minute], from: time.date)
                let minute = Double(c.minute ?? 0), hour = Double((c.hour ?? 0) % 12) + minute / 60
                for i in 0..<60 {
                    let big = i % 5 == 0
                    let d: CGFloat = big ? 4.6 : 2
                    let p = at(Double(i) / 60, r - 5)
                    let past = Double(i) <= minute
                    let color = big ? Ink.sand : (past ? theme.hot : Color.white.opacity(0.2))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)), with: .color(color))
                }
                func hand(_ turn: Double, _ long: CGFloat, _ wide: CGFloat, _ color: Color) {
                    var path = Path()
                    path.move(to: at(turn + 0.5, r * 0.1))
                    path.addLine(to: at(turn, long))
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: wide, lineCap: .round))
                }
                hand(hour / 12, r * 0.5, 5.5, Ink.sand)
                hand(minute / 60, r * 0.76, 3.6, Ink.sand)
                context.fill(Path(ellipseIn: CGRect(x: middle.x - 4.5, y: middle.y - 4.5, width: 9, height: 9)), with: .color(theme.hot))
            }
            .accessibilityElement()
            .accessibilityLabel(Clock.time(time.date, long: Live.shared.choices.twentyFourHours))
        }
    }
}

struct DigitalCard: View {
    @ObservedObject private var live = Live.shared
    let size: GadgetSize

    var body: some View {
        TimelineView(.everyMinute) { time in
            VStack(alignment: .leading, spacing: 10) {
                DotText(text: Clock.time(time.date, long: live.choices.twentyFourHours))
                Text(time.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .loud(size == .small ? 12 : 14).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }
}

struct FlipCard: View {
    @ObservedObject private var live = Live.shared
    @ObservedObject private var theme = Theme.shared
    let size: GadgetSize

    var body: some View {
        TimelineView(.everyMinute) { time in
            let parts = Clock.time(time.date, long: live.choices.twentyFourHours).split(separator: ":").map(String.init)
            HStack(spacing: size == .small ? 6 : 10) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in leaf(part) }
            }
        }
    }

    private func leaf(_ text: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.18), location: 0), .init(color: Color.white.opacity(0.08), location: 0.5),
                    .init(color: Color.black.opacity(0.22), location: 0.5), .init(color: Color.black.opacity(0.08), location: 1),
                ], startPoint: .top, endPoint: .bottom))
            Text(text).font(.system(size: size == .small ? 44 : 84, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(Ink.sand)
                .contentTransition(.numericText())
                .animation(theme.spring, value: text)
            Rectangle().fill(Color.black.opacity(0.4)).frame(height: 1.5)
        }
    }
}

struct WordsCard: View {
    @ObservedObject private var theme = Theme.shared
    private static let numbers = [
        "Twelve", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven",
    ]

    static func say(_ date: Date) -> (String, String) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let step = Int((Double(c.minute ?? 0) / 5).rounded()) % 12
        let up = Int((Double(c.minute ?? 0) / 5).rounded()) == 12
        let hour = (c.hour ?? 0) + (up || step > 6 ? 1 : 0)
        let name = numbers[hour % 12]
        let words = ["", "Five Past", "Ten Past", "Quarter Past", "Twenty Past", "Twenty-Five Past", "Half Past",
                     "Twenty-Five To", "Twenty To", "Quarter To", "Ten To", "Five To"]
        return step == 0 ? (name, "O'Clock") : (words[step], name)
    }

    var body: some View {
        TimelineView(.everyMinute) { time in
            let said = WordsCard.say(time.date)
            VStack(alignment: .leading, spacing: 0) {
                Text("It Is").quiet(13)
                Text(said.0).font(.system(size: 26, weight: .bold, design: .rounded)).foregroundColor(Ink.sand)
                Text(said.1).font(.system(size: 26, weight: .bold, design: .rounded)).foregroundColor(theme.hot)
            }
            .minimumScaleFactor(0.6).lineLimit(2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

struct WorldCard: View {
    @ObservedObject private var live = Live.shared

    var body: some View {
        TimelineView(.everyMinute) { time in
            VStack(spacing: 8) {
                CardHead(gadget: .worldClock)
                ForEach(live.choices.clocks.prefix(4), id: \.self) { id in
                    let zone = TimeZone(identifier: id) ?? .current
                    let away = (zone.secondsFromGMT(for: time.date) - TimeZone.current.secondsFromGMT(for: time.date)) / 3600
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Glance.city(id)).loud(12).lineLimit(1)
                            Text(away == 0 ? "Same Time" : "\(away > 0 ? "+" : "")\(away) Hours").quiet(9.5)
                        }
                        Spacer(minLength: 2)
                        Text(Clock.time(time.date, zone: zone, long: live.choices.twentyFourHours))
                            .font(.system(size: 14, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct MonthCard: View {
    @ObservedObject private var theme = Theme.shared
    let size: GadgetSize

    /// The days of this month, week by week. 0 is an empty place.
    private func weeks(_ now: Date) -> [[Int]] {
        let calendar = Calendar.current
        guard let month = calendar.dateInterval(of: .month, for: now),
              let count = calendar.range(of: .day, in: .month, for: now)?.count else { return [] }
        let first = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        var all = Array(repeating: 0, count: first) + Array(1...count)
        all += Array(repeating: 0, count: (7 - all.count % 7) % 7)
        return stride(from: 0, to: all.count, by: 7).map { Array(all[$0..<$0 + 7]) }
    }

    private var letters: [String] {
        let all = Calendar.current.veryShortStandaloneWeekdaySymbols, first = Calendar.current.firstWeekday - 1
        return Array(all[first...] + all[..<first])
    }

    var body: some View {
        TimelineView(.everyMinute) { time in
            let today = Calendar.current.component(.day, from: time.date)
            let big = size == .large, disk: CGFloat = big ? 30 : 17
            VStack(spacing: big ? 8 : 4) {
                HStack {
                    Text(time.date.formatted(.dateTime.month(.wide))).font(.system(size: big ? 19 : 12, weight: .bold)).foregroundColor(theme.hot)
                    Spacer()
                    Text("W\(Calendar(identifier: .iso8601).component(.weekOfYear, from: time.date))").quiet(10)
                }
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in Text(letters[i]).quiet(big ? 12 : 9).frame(maxWidth: .infinity) }
                }
                ForEach(Array(weeks(time.date).enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { i in
                            Text(week[i] == 0 ? "" : "\(week[i])")
                                .font(.system(size: big ? 15 : 10, weight: week[i] == today ? .heavy : .medium).monospacedDigit())
                                .foregroundColor(week[i] == today ? Ink.back : Ink.sand)
                                .background(Circle().fill(week[i] == today ? theme.hot : .clear).frame(width: disk, height: disk))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
        }
    }
}

struct UpNextCard: View {
    @ObservedObject private var probe = Probe.shared
    @ObservedObject private var live = Live.shared
    @ObservedObject private var theme = Theme.shared
    let size: GadgetSize

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            CardHead(gadget: .upNext)
            if !probe.calendarOpen {
                Text("Gimbal can show your next events here.").quiet(11.5)
                Button("Allow Calendar…") { probe.askCalendar() }.buttonStyle(PillButton(on: true))
            } else if probe.meetings.isEmpty {
                Text("Nothing planned today or tomorrow.").loud(12.5)
            } else {
                ForEach(probe.meetings.prefix(size == .large ? 7 : 2)) { meeting in row(meeting) }
            }
            Spacer(minLength: 0)
        }
        .modifier(Looks(gadget: .upNext))
    }

    private func row(_ meeting: Meeting) -> some View {
        HStack(spacing: 8) {
            Capsule(style: .circular).fill(Color(nsColor: meeting.color)).frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(meeting.title).loud(12).lineLimit(1)
                Text(when(meeting)).quiet(10).lineLimit(1)
            }
            Spacer(minLength: 0)
            if let link = meeting.link {
                Button("Join") { NSWorkspace.shared.open(link) }.buttonStyle(PillButton(on: true))
            }
        }
    }

    private func when(_ meeting: Meeting) -> String {
        let tomorrow = Calendar.current.isDateInTomorrow(meeting.start) ? "Tomorrow " : ""
        if meeting.allDay { return tomorrow.isEmpty ? "All Day" : "Tomorrow" }
        let long = live.choices.twentyFourHours
        return tomorrow + Clock.time(meeting.start, long: long) + " – " + Clock.time(meeting.end, long: long)
    }
}

struct CountdownCard: View {
    @ObservedObject private var live = Live.shared
    @ObservedObject private var theme = Theme.shared
    let size: GadgetSize

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 6) {
                CardHead(gadget: .countdown)
                if let mark = Glance.nextMark(live.choices), let days = Clock.daysUntil(mark.day) {
                    Spacer(minLength: 0)
                    DotText(text: "\(days)", color: theme.hot).frame(width: CGFloat(DotText.columns("\(days)")) * 6.6, height: 46)
                    Text(days == 1 ? "Day Until \(mark.name)" : "Days Until \(mark.name)").loud(12.5).lineLimit(2)
                } else {
                    Text("Add a date in the settings of Desktop Widgets.").quiet(11.5)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct ProgressCard: View {
    var body: some View {
        TimelineView(.everyMinute) { time in
            VStack(alignment: .leading, spacing: 7) {
                bar("Today", Glance.part(of: .day, time.date))
                bar("This Week", Glance.part(of: .weekOfYear, time.date))
                bar("This Month", Glance.part(of: .month, time.date))
                bar("This Year", Glance.part(of: .year, time.date))
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func bar(_ name: String, _ value: Double) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(name).loud(11)
                Spacer()
                Text("\(Int(value * 100))%").font(.system(size: 11, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand)
            }
            DotBar(value: value)
        }
    }
}

struct YearCard: View {
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        TimelineView(.everyMinute) { time in
            let day = Calendar.current.ordinality(of: .day, in: .year, for: time.date) ?? 1
            let all = Calendar.current.range(of: .day, in: .year, for: time.date)?.count ?? 365
            VStack(spacing: 7) {
                Canvas { context, size in
                    let shape = Double(size.width / max(1, size.height))
                    let columns = max(1, Int((Double(all) * shape).squareRoot().rounded(.up)))
                    let rows = Int((Double(all) / Double(columns)).rounded(.up))
                    let gap = min(size.width / CGFloat(columns), size.height / CGFloat(rows)), d = gap * 0.62
                    for i in 0..<all {
                        let x = (CGFloat(i % columns) + 0.5) * gap, y = (CGFloat(i / columns) + 0.5) * gap
                        let now = i + 1 == day
                        let color = now ? theme.hot : (i + 1 < day ? Ink.sand.opacity(0.8) : Color.white.opacity(0.17))
                        let wide = now ? gap * 0.95 : d
                        context.fill(Path(ellipseIn: CGRect(x: x - wide / 2, y: y - wide / 2, width: wide, height: wide)), with: .color(color))
                    }
                }
                HStack {
                    Text("Day \(day)").loud(11)
                    Spacer()
                    Text("\(all - day) Left").quiet(11)
                }
            }
        }
    }
}

/// The lit part of the moon, drawn with dots.
struct MoonPicture: View {
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2, gap = max(2.6, r / 11), d = gap * 0.8
            let steps = Int(r / gap)
            for row in -steps...steps {
                for column in -steps...steps {
                    let x = Double(column) * Double(gap) / Double(r), y = Double(row) * Double(gap) / Double(r)
                    let far = x * x + y * y
                    guard far <= 0.97 else { continue }
                    let edge = (1 - y * y).squareRoot() * cos(phase * 2 * Double.pi)
                    let lit = phase < 0.5 ? x > edge : x < -edge
                    let shade = lit ? 0.72 + 0.28 * (1 - far) : 0.13
                    let p = CGPoint(x: size.width / 2 + CGFloat(x) * r, y: size.height / 2 + CGFloat(y) * r)
                    context.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)), with: .color(Ink.sand.opacity(shade)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct MoonCard: View {
    let size: GadgetSize

    var body: some View {
        TimelineView(.everyMinute) { time in
            let moon = Sky.moon(time.date), days = Sky.daysToFull(time.date)
            let layout = size == .small ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 18))
            layout {
                MoonPicture(phase: moon.phase)
                VStack(spacing: 1) {
                    Text(Sky.moonName(moon.phase)).loud(12.5).lineLimit(1).minimumScaleFactor(0.8)
                    Text(days == 0 ? "\(Int((moon.lit * 100).rounded()))% Lit" : "Full In \(days) Days").quiet(10.5)
                }
            }
        }
    }
}

struct DaylightCard: View {
    @ObservedObject private var live = Live.shared
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        TimelineView(.everyMinute) { time in
            let sun = Sky.sun(time.date, latitude: live.choices.latitude, longitude: live.choices.longitude)
            VStack(spacing: 6) {
                CardHead(gadget: .daylight, end: live.choices.city)
                if let sun = sun {
                    arc(sun.rise, sun.set, time.date)
                    HStack {
                        Text(Clock.time(sun.rise, long: live.choices.twentyFourHours)).loud(12)
                        Spacer()
                        Text(Clock.words(sun.set.timeIntervalSince(sun.rise))).quiet(10.5)
                        Spacer()
                        Text(Clock.time(sun.set, long: live.choices.twentyFourHours)).loud(12)
                    }
                } else {
                    Text("The sun does not rise or set here today.").quiet(11.5)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func arc(_ rise: Date, _ set: Date, _ now: Date) -> some View {
        let part = now.timeIntervalSince(rise) / max(1, set.timeIntervalSince(rise))
        return Canvas { context, size in
            let count = 25
            func at(_ t: Double) -> CGPoint {
                CGPoint(x: 6 + CGFloat(t) * (size.width - 12), y: size.height - 6 - CGFloat(sin(t * Double.pi)) * (size.height - 16))
            }
            for i in 0..<count {
                let t = Double(i) / Double(count - 1), p = at(t)
                let past = t <= part
                context.fill(Path(ellipseIn: CGRect(x: p.x - 1.7, y: p.y - 1.7, width: 3.4, height: 3.4)), with: .color(past ? theme.warm : Color.white.opacity(0.2)))
            }
            if part >= 0 && part <= 1 {
                let p = at(part)
                context.fill(Path(ellipseIn: CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22)), with: .color(theme.hot.opacity(0.25)))
                context.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(theme.hot))
            }
        }
        .accessibilityHidden(true)
    }
}

struct WeekendCard: View {
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        TimelineView(.everyMinute) { time in
            let left = Glance.weekend(time.date)
            VStack(alignment: .leading, spacing: 4) {
                CardHead(gadget: .weekend)
                Spacer(minLength: 0)
                Text(left == "Now" ? "It Is Weekend" : left).font(.system(size: 27, weight: .bold, design: .rounded))
                    .foregroundColor(theme.hot).minimumScaleFactor(0.6).lineLimit(2)
                Text(left == "Now" ? "Enjoy it." : "Until Saturday").loud(12.5)
                DotBar(value: Glance.part(of: .weekOfYear, time.date))
            }
        }
    }
}
