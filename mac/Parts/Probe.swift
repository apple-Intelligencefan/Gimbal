import AppKit
import EventKit
import SwiftUI

/// The choices of the widgets, live.
final class Live: ObservableObject {
    static let shared = Live()
    @Published var choices = GadgetChoices()
}

struct DeviceCharge: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let percent: Int
    let symbol: String
}

struct DevServer: Identifiable, Equatable {
    var id: Int { port }
    let port: Int
    let name: String
}

struct Repo: Identifiable, Equatable {
    var id: String { path }
    let path: String
    let branch: String
    let changes: Int
    var name: String { (path as NSString).lastPathComponent }
}

struct Meeting: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let color: NSColor
    let link: URL?
}

/// Things that take a moment to find out. Each one is only looked up while its widget is on the screen.
final class Probe: ObservableObject {
    static let shared = Probe()
    @Published private(set) var devices: [DeviceCharge] = []
    @Published private(set) var servers: [DevServer] = []
    @Published private(set) var repos: [Repo] = []
    @Published private(set) var containers: [String] = []
    @Published private(set) var ping: Double?
    @Published private(set) var pingPast: [Double] = []
    @Published private(set) var ai: AIUsage?
    @Published private(set) var aiLooked = false
    @Published private(set) var meetings: [Meeting] = []
    @Published private(set) var calendarOpen = Probe.calendarAllowed

    private let calendar = EKEventStore()
    private var last: [Gadget: Date] = [:]

    /// Seconds between two looks. nil for widgets that need none.
    static func pause(_ gadget: Gadget) -> Double? {
        switch gadget {
        case .devices: return 300
        case .servers: return 20
        case .git, .containers: return 30
        case .ping: return 10
        case .claude: return 180
        case .upNext, .calendar: return 60
        default: return nil
        }
    }

    func look(_ gadget: Gadget) {
        guard let pause = Probe.pause(gadget), !Pulse.shared.asleep else { return }
        // Two copies of the same widget share one look.
        if let before = last[gadget], Date().timeIntervalSince(before) < pause * 0.6 { return }
        last[gadget] = Date()
        switch gadget {
        case .devices: findDevices()
        case .servers: findServers()
        case .git: findRepos()
        case .containers: findContainers()
        case .ping: askHost()
        case .claude: askClaude()
        case .upNext, .calendar: readCalendar()
        default: break
        }
    }

    func again(_ gadget: Gadget) {
        last[gadget] = nil
        look(gadget)
    }

    // MARK: Calendar

    static var calendarAllowed: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) { return status == .fullAccess }
        return status == .authorized
    }

    func askCalendar() {
        let answer: (Bool, Error?) -> Void = { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.calendarOpen = Probe.calendarAllowed
                self?.again(.upNext)
            }
        }
        if #available(macOS 14.0, *) {
            calendar.requestFullAccessToEvents(completion: answer)
        } else {
            calendar.requestAccess(to: .event, completion: answer)
        }
    }

    private func readCalendar() {
        calendarOpen = Probe.calendarAllowed
        guard calendarOpen else { return }
        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 2, to: Calendar.current.startOfDay(for: now)) ?? now
        let found = calendar.events(matching: calendar.predicateForEvents(withStart: now, end: end, calendars: nil))
        meetings = found.sorted { $0.startDate < $1.startDate }.prefix(12).map { event in
            Meeting(
                id: (event.eventIdentifier ?? UUID().uuidString) + String(event.startDate.timeIntervalSince1970),
                title: event.title ?? "Event", start: event.startDate, end: event.endDate, allDay: event.isAllDay,
                color: event.calendar?.color ?? .systemRed, link: Probe.callLink(event))
        }
    }

    private static func callLink(_ event: EKEvent) -> URL? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "facetime.apple.com"]
        if let url = event.url, let host = url.host, hosts.contains(where: { host.hasSuffix($0) }) { return url }
        let text = [event.location, event.notes].compactMap { $0 }.joined(separator: " ")
        guard let finder = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        for match in finder.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            if let url = match.url, let host = url.host, hosts.contains(where: { host.hasSuffix($0) }) { return url }
        }
        return nil
    }

    // MARK: Devices and developer tools

    private func findDevices() {
        Tool.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"], seconds: 15) { [weak self] text in
            guard let all = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
                  let first = (all["SPBluetoothDataType"] as? [[String: Any]])?.first,
                  let connected = first["device_connected"] as? [[String: Any]] else {
                self?.devices = []
                return
            }
            var out: [DeviceCharge] = []
            for entry in connected {
                for (name, value) in entry {
                    guard let info = value as? [String: Any] else { continue }
                    let levels = ["device_batteryLevelMain", "device_batteryLevel", "device_batteryLevelLeft", "device_batteryLevelRight"]
                        .compactMap { info[$0] as? String }
                        .compactMap { Int($0.trimmingCharacters(in: CharacterSet(charactersIn: "% "))) }
                    guard let lowest = levels.min() else { continue }
                    let kind = (info["device_minorType"] as? String ?? "").lowercased()
                    let symbol = kind.contains("mouse") ? "magicmouse.fill"
                        : kind.contains("keyboard") ? "keyboard.fill"
                        : kind.contains("trackpad") ? "rectangle.fill" : "headphones"
                    out.append(DeviceCharge(name: name, percent: lowest, symbol: symbol))
                }
            }
            self?.devices = out.sorted { $0.percent < $1.percent }
        }
    }

    private func findServers() {
        Tool.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "cn"]) { [weak self] text in
            var name = ""
            var found: [Int: String] = [:]
            let system = ["rapportd", "ControlCe", "ControlCenter", "sharingd", "identityservicesd", "launchd", "Gimbal"]
            for line in text.split(separator: "\n") {
                if line.hasPrefix("c") { name = String(line.dropFirst()) }
                if line.hasPrefix("n"), let port = line.split(separator: ":").last.flatMap({ Int($0) }),
                   !system.contains(where: { name.hasPrefix($0) }) { found[port] = name }
            }
            self?.servers = found.map { DevServer(port: $0.key, name: $0.value) }.sorted { $0.port < $1.port }
        }
    }

    private func findRepos() {
        let folders = Live.shared.choices.gitFolders
        guard !folders.isEmpty else {
            repos = []
            return
        }
        let keep = Set(folders)
        repos.removeAll { !keep.contains($0.path) }
        for folder in folders {
            // Only reads: no fetch, no lock, no change to the project.
            Tool.run("/usr/bin/git", ["--no-optional-locks", "status", "--porcelain=v1", "--branch"], folder: folder) { [weak self] text in
                guard let self = self else { return }
                let lines = text.split(separator: "\n")
                guard let head = lines.first else { return }
                let branch = head.dropFirst(3).components(separatedBy: "...").first ?? "?"
                let new = Repo(path: folder, branch: branch, changes: lines.count - 1)
                if let at = self.repos.firstIndex(where: { $0.path == folder }) {
                    if self.repos[at] != new { self.repos[at] = new }
                } else {
                    self.repos.append(new)
                }
            }
        }
    }

    private func findContainers() {
        let places = ["/usr/local/bin/docker", "/opt/homebrew/bin/docker", "/Applications/Docker.app/Contents/Resources/bin/docker"]
        guard let docker = places.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { return }
        Tool.run(docker, ["ps", "--format", "{{.Names}}"]) { [weak self] text in
            self?.containers = text.split(separator: "\n").map(String.init)
        }
    }

    private func askHost() {
        let host = Live.shared.choices.pingHost
        // A host name that starts with a dash would be read as an option.
        guard !host.isEmpty, !host.hasPrefix("-") else { return }
        Tool.run("/sbin/ping", ["-c", "1", "-t", "2", host]) { [weak self] text in
            guard let self = self else { return }
            let time = text.components(separatedBy: "time=").dropFirst().first?.split(separator: " ").first.flatMap { Double($0) }
            self.ping = time
            self.pingPast = Array((self.pingPast + [time ?? 0]).suffix(40))
        }
    }

    /// Runs Gimbal's own script, here or on the computer that your chats run on. It answers with numbers and chat names only.
    private func askClaude() {
        guard let script = Bundle.main.url(forResource: "ai-usage", withExtension: "pl") else { return }
        let take: (String) -> Void = { [weak self] text in
            guard let self = self else { return }
            self.aiLooked = true
            // No answer keeps the last numbers.
            if let new = AIUsage.read(text), new != self.ai { self.ai = new }
        }
        var host = Live.shared.choices.aiHost.trimmingCharacters(in: .whitespaces)
        if host.isEmpty { host = GB.updateHost }
        if AIUsage.goodHost(host) {
            Tool.run("/usr/bin/ssh", ["-o", "BatchMode=yes", "-o", "ConnectTimeout=10", host, "perl -"], input: script, seconds: 90, done: take)
        } else {
            Tool.run("/usr/bin/perl", [script.path], seconds: 90, done: take)
        }
    }

    /// An example for the pictures.
    func pretend(_ usage: AIUsage) { ai = usage }
}

/// Looks again now and then, and stops the moment the widget is gone.
struct Looks: ViewModifier {
    @Environment(\.shown) private var shown
    let gadget: Gadget

    func body(content: Content) -> some View {
        content.task(id: gadget.rawValue + (shown ? "" : "-hidden")) {
            guard shown, let pause = Probe.pause(gadget) else { return }
            while !Task.isCancelled {
                Probe.shared.look(gadget)
                try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
            }
        }
    }
}
