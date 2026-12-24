import AppKit
import SwiftUI

/// One widget in a few words: for a place in the Dock, the menu bar and the closed notch.
struct Glance {
    var symbol: String
    var main: String
    var line = ""
    var level: Double?

    static func of(_ gadget: Gadget, _ now: Date = Date()) -> Glance {
        let hub = Hub.shared, pulse = Pulse.shared, probe = Probe.shared
        let choices = Live.shared.choices
        let long = choices.twentyFourHours
        switch gadget {
        case .clock, .digital, .flip, .words:
            return Glance(symbol: gadget.symbol, main: Clock.time(now, long: long), line: now.formatted(.dateTime.weekday().day().month()))
        case .worldClock:
            let id = choices.clocks.first ?? "Europe/Amsterdam"
            return Glance(symbol: gadget.symbol, main: Clock.time(now, zone: TimeZone(identifier: id) ?? .current, long: long), line: city(id))
        case .calendar:
            return Glance(symbol: gadget.symbol, main: now.formatted(.dateTime.day().month()), line: "Week \(Calendar(identifier: .iso8601).component(.weekOfYear, from: now))")
        case .upNext:
            guard let next = probe.meetings.first(where: { !$0.allDay }) else {
                return Glance(symbol: gadget.symbol, main: probe.calendarOpen ? "Free" : "Allow", line: "Up Next")
            }
            let away = next.start.timeIntervalSince(now)
            return Glance(symbol: gadget.symbol, main: away <= 0 ? "Now" : "In " + Clock.words(away), line: next.title)
        case .countdown:
            guard let mark = nextMark(choices), let days = Clock.daysUntil(mark.day) else { return Glance(symbol: gadget.symbol, main: "None", line: "Countdown") }
            return Glance(symbol: gadget.symbol, main: days == 0 ? "Today" : "\(days) Days", line: mark.name)
        case .progress, .yearDots:
            let part = yearPart(now)
            return Glance(symbol: gadget.symbol, main: "\(Int(part * 100))%", line: "Of The Year", level: part)
        case .moon:
            let moon = Sky.moon(now)
            return Glance(symbol: gadget.symbol, main: "\(Int((moon.lit * 100).rounded()))%", line: Sky.moonName(moon.phase), level: moon.lit)
        case .daylight:
            guard let sun = Sky.sun(now, latitude: choices.latitude, longitude: choices.longitude) else {
                return Glance(symbol: gadget.symbol, main: "None", line: "No Sunset Today")
            }
            let rises = now < sun.rise || now > sun.set
            let next = now > sun.set ? sun.rise.addingTimeInterval(86400) : (rises ? sun.rise : sun.set)
            return Glance(symbol: rises ? "sunrise.fill" : "sunset.fill", main: Clock.time(next, long: long), line: rises ? "Sunrise" : "Sunset")
        case .weekend:
            return Glance(symbol: gadget.symbol, main: weekend(now), line: "Weekend")
        case .timer:
            let left = hub.timerLeft
            let set = left > 0
            return Glance(symbol: "timer", main: set ? Clock.left(left) : "\(choices.timerMinutes):00", line: hub.timerRunning ? "Timer" : (set ? "Paused" : "Click To Start"),
                          level: set && hub.data.timerLength > 0 ? left / hub.data.timerLength : 0)
        case .pomodoro:
            guard let end = hub.data.roundEnd else { return Glance(symbol: gadget.symbol, main: "\(choices.focusMinutes):00", line: "Focus", level: 0) }
            let whole = Double(hub.data.roundIsRest ? choices.restMinutes : choices.focusMinutes) * 60
            let left = max(0, end.timeIntervalSince(now))
            return Glance(symbol: hub.data.roundIsRest ? "cup.and.saucer.fill" : gadget.symbol, main: Clock.left(left), line: hub.data.roundIsRest ? "Rest" : "Focus", level: left / whole)
        case .stopwatch:
            return Glance(symbol: gadget.symbol, main: Clock.left(floor(hub.watchTime)), line: hub.data.watchStart == nil ? "Stopwatch" : "Running")
        case .todo:
            let open = hub.data.todos.filter { !$0.done }
            return Glance(symbol: gadget.symbol, main: open.isEmpty ? "Done" : "\(open.count) To Do", line: open.first?.text ?? "All Clear")
        case .note:
            let first = hub.data.note.split(separator: "\n").first.map(String.init) ?? ""
            return Glance(symbol: gadget.symbol, main: first.isEmpty ? "Note" : String(first.prefix(18)), line: "Note")
        case .counter: return Glance(symbol: gadget.symbol, main: "\(hub.data.counter)", line: "Counter")
        case .breathe: return Glance(symbol: gadget.symbol, main: "Breathe", line: "One Minute")
        case .music:
            guard let track = Music.shared.track else { return Glance(symbol: gadget.symbol, main: "Nothing Playing", line: "Music Or Spotify") }
            return Glance(symbol: gadget.symbol, main: track.title, line: track.artist, level: track.length > 0 ? track.now(now) / track.length : nil)
        case .photos: return Glance(symbol: gadget.symbol, main: "Photos", line: "Photo Frame")
        case .mirror: return Glance(symbol: gadget.symbol, main: "Mirror", line: "Press And Hold")
        case .battery:
            let power = Power.shared
            guard let percent = power.percent else { return Glance(symbol: "powerplug.fill", main: "Power", line: "No Battery") }
            return Glance(symbol: power.symbol, main: "\(percent)%", line: power.line, level: Double(percent) / 100)
        case .devices:
            guard let low = probe.devices.first else { return Glance(symbol: gadget.symbol, main: "None", line: "Devices") }
            return Glance(symbol: low.symbol, main: "\(low.percent)%", line: low.name, level: Double(low.percent) / 100)
        case .sound:
            let level = Speaker.shared.level
            return Glance(symbol: Speaker.symbol(level), main: "\(Int((level * 100).rounded()))%", line: "Sound", level: level)
        case .keepAwake:
            guard let until = hub.awakeUntil else { return Glance(symbol: "cup.and.saucer", main: "Off", line: "Keep Awake") }
            return Glance(symbol: gadget.symbol, main: until == .distantFuture ? "On" : Clock.words(max(60, until.timeIntervalSince(now))), line: "Awake", level: 1)
        case .activity: return Glance(symbol: gadget.symbol, main: "\(Int((pulse.cpu * 100).rounded()))%", line: "Memory \(Int((pulse.memory * 100).rounded()))%", level: pulse.cpu)
        case .network: return Glance(symbol: gadget.symbol, main: "↓ " + Clock.bytes(pulse.down) + "/s", line: "↑ " + Clock.bytes(pulse.up) + "/s")
        case .storage:
            let disk = Pulse.disk
            return Glance(symbol: gadget.symbol, main: Clock.bytes(disk.free), line: "Free", level: 1 - disk.free / max(1, disk.total))
        case .health:
            return Glance(symbol: gadget.symbol, main: "Up " + Clock.words(now.timeIntervalSince(Pulse.started)), line: healthLine)
        case .wifi:
            guard let signal = pulse.signal else { return Glance(symbol: "wifi.slash", main: "Off", line: "Wi-Fi") }
            return Glance(symbol: gadget.symbol, main: "\(signal) dBm", line: signalWord(signal), level: signalPart(signal))
        case .heat:
            guard let heat = pulse.heat else { return Glance(symbol: gadget.symbol, main: "–", line: "No Sensor") }
            return Glance(symbol: gadget.symbol, main: "\(Int(heat.rounded()))°", line: pulse.fan.map { "\(Int($0)) RPM" } ?? "Processor", level: heat / 100)
        case .lock: return Glance(symbol: gadget.symbol, main: "Lock", line: "Click To Lock")
        case .appearance:
            let dark = Appearance.isDark
            return Glance(symbol: dark ? "moon.fill" : "sun.max.fill", main: dark ? "Dark" : "Light", line: "Appearance")
        case .launcher: return Glance(symbol: gadget.symbol, main: "Favorites", line: "Press And Hold")
        case .colors: return Glance(symbol: gadget.symbol, main: hub.data.colors.first.map { "#" + $0 } ?? "Pick", line: "Color")
        case .shelf:
            let count = hub.data.shelf.count
            return Glance(symbol: gadget.symbol, main: count == 1 ? "1 File" : "\(count) Files", line: "Shelf")
        case .clips: return Glance(symbol: gadget.symbol, main: "\(ClipStore.shared.items.count) Copies", line: "Clipboard")
        case .calculator, .qr, .converter, .generator, .dictionary, .stamp:
            return Glance(symbol: gadget.symbol, main: gadget.title, line: "Press And Hold")
        case .servers: return Glance(symbol: gadget.symbol, main: "\(probe.servers.count) Running", line: probe.servers.first.map { ":\($0.port) \($0.name)" } ?? "Dev Servers")
        case .git:
            guard let repo = probe.repos.first else { return Glance(symbol: gadget.symbol, main: "Add One", line: "Git") }
            return Glance(symbol: gadget.symbol, main: repo.branch, line: repo.changes == 0 ? "\(repo.name) · Clean" : "\(repo.name) · \(repo.changes) Changes")
        case .containers: return Glance(symbol: gadget.symbol, main: "\(probe.containers.count) Running", line: probe.containers.first ?? "Containers")
        case .ping: return Glance(symbol: gadget.symbol, main: probe.ping.map { "\(Int($0.rounded())) ms" } ?? "No Answer", line: choices.pingHost)
        case .claude:
            guard let ai = probe.ai else { return Glance(symbol: gadget.symbol, main: "–", line: "AI Usage") }
            guard let limit = ai.fiveHours else { return Glance(symbol: gadget.symbol, main: short(ai.today), line: "Tokens Today") }
            let reset = limit.reset.flatMap { $0 > now ? "Resets In " + AIUsage.wait($0, now) : nil }
            return Glance(symbol: gadget.symbol, main: "\(Int(limit.percent.rounded()))%", line: reset ?? "5 Hour Limit", level: limit.percent / 100)
        }
    }

    static func nextMark(_ choices: GadgetChoices) -> DateMark? {
        choices.countdowns.filter { (Clock.daysUntil($0.day) ?? -1) >= 0 }.min { $0.day < $1.day }
    }

    static func city(_ id: String) -> String {
        (id.split(separator: "/").last.map(String.init) ?? id).replacingOccurrences(of: "_", with: " ")
    }

    static func short(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
        return n >= 1000 ? "\(n / 1000)K" : "\(n)"
    }

    static func yearPart(_ now: Date) -> Double { part(of: .year, now) }

    static func part(of unit: Calendar.Component, _ now: Date) -> Double {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        guard let span = calendar.dateInterval(of: unit, for: now) else { return 0 }
        return now.timeIntervalSince(span.start) / span.duration
    }

    static func weekend(_ now: Date) -> String {
        if Calendar.current.isDateInWeekend(now) { return "Now" }
        guard let next = Calendar.current.nextWeekend(startingAfter: now) else { return "Soon" }
        let left = next.start.timeIntervalSince(now)
        let days = Int(left / 86400), hours = Int(left / 3600) % 24
        return days > 0 ? "\(days)d \(hours)h" : "\(hours)h"
    }

    static func signalPart(_ dbm: Int) -> Double { min(1, max(0, (Double(dbm) + 90) / 50)) }

    static func signalWord(_ dbm: Int) -> String {
        if dbm > -55 { return "Excellent" }
        if dbm > -67 { return "Good" }
        return dbm > -75 ? "Fair" : "Weak"
    }

    static var healthLine: String {
        switch ProcessInfo.processInfo.thermalState {
        case .serious, .critical: return "Hot"
        default: break
        }
        switch Pulse.pressure {
        case 4: return "Memory Full"
        case 2: return "Memory Busy"
        default: return "Running Smoothly"
        }
    }
}

/// The sound level, live. macOS says when it changes.
final class Speaker: ObservableObject {
    static let shared = Speaker()
    @Published private(set) var level = Sound.level ?? 0
    var onChange: ((Double) -> Void)?
    private var watching = SoundWatch()

    init() {
        watching.start { [weak self] in
            guard let self = self else { return }
            let now = Sound.level ?? 0
            guard abs(now - self.level) > 0.001 else { return }
            self.level = now
            self.onChange?(now)
        }
    }

    func set(_ new: Double) {
        Sound.set(min(1, max(0, new)))
    }

    static func symbol(_ level: Double) -> String {
        if level <= 0.001 { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        return level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }
}

/// Light or dark mode for the whole Mac.
enum Appearance {
    private typealias Setter = @convention(c) (Bool) -> Void

    static var isDark: Bool {
        UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String == "Dark"
    }

    static func toggle() {
        let dark = !isDark
        if let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
           let symbol = dlsym(library, "SLSSetAppearanceThemeLegacy") {
            unsafeBitCast(symbol, to: Setter.self)(dark)
            return
        }
        // Asks macOS for permission the first time.
        let script = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark)"
        Media.line.async { _ = NSAppleScript(source: script)?.executeAndReturnError(nil) }
    }
}
