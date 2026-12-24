import AppKit
import IOKit.pwr_mgt
import SwiftUI

struct Todo: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var text: String
    var done = false
}

/// What the Dock, the notch, the menu bar and the desktop share: one timer, one note, one list, one shelf.
struct HubData: Codable, Equatable {
    var timerEnd: Date?
    var timerLength = 0.0
    var timerLeft: Double?
    var watchStart: Date?
    var watchBefore = 0.0
    var laps: [Double] = []
    var roundEnd: Date?
    var roundIsRest = false
    var rounds = 0
    var roundDay = ""
    var todos: [Todo] = []
    var note = ""
    var counter = 0
    var shelf: [String] = []
    var colors: [String] = []
}

final class Hub: ObservableObject {
    static let shared = Hub()
    @Published var data = HubData() { didSet { if data != oldValue { saveSoon() } } }
    @Published private(set) var awakeUntil: Date?
    /// Shows a short sign: a symbol, a title and a line.
    var sign: ((String, String, String) -> Void)?

    private var saving: Timer?
    private var alarms: [String: Timer] = [:]
    private var assertion: IOPMAssertionID = 0

    init() {
        if let raw = try? Data(contentsOf: Store.shared("shared.json")),
           let saved = try? JSONDecoder().decode(HubData.self, from: raw) { data = saved }
        // A timer that ended while Gimbal was not running is over.
        if let end = data.timerEnd, end < Date() { data.timerEnd = nil }
        if let end = data.roundEnd, end < Date() { data.roundEnd = nil }
        setAlarms()
    }

    private func saveSoon() {
        setAlarms()
        saving?.invalidate()
        let timer = Timer(timeInterval: 0.8, repeats: false) { [weak self] _ in self?.saveNow() }
        RunLoop.main.add(timer, forMode: .common)
        saving = timer
    }

    func saveNow() {
        guard !Stage.shared.trying else { return }
        saving?.invalidate()
        saving = nil
        do {
            try FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
            try Store.encode(data).write(to: Store.shared("shared.json"), options: .atomic)
        } catch {
            NSLog("Gimbal could not save the shared notes and timers: \(error.localizedDescription)")
        }
    }

    // MARK: Alarms

    private func setAlarms() {
        alarm("timer", data.timerEnd) { [weak self] in
            self?.data.timerEnd = nil
            self?.ring("timer", "Time Is Up", "Your timer is done.")
        }
        alarm("round", data.roundEnd) { [weak self] in self?.roundEnded() }
        alarm("awake", awakeUntil) { [weak self] in self?.sleepAgain() }
    }

    private func alarm(_ name: String, _ date: Date?, _ work: @escaping () -> Void) {
        if let old = alarms[name], let date = date, old.isValid, abs(old.fireDate.timeIntervalSince(date)) < 0.01 { return }
        alarms[name]?.invalidate()
        alarms[name] = nil
        guard let date = date else { return }
        let timer = Timer(fire: date, interval: 0, repeats: false) { _ in work() }
        RunLoop.main.add(timer, forMode: .common)
        alarms[name] = timer
    }

    private func ring(_ symbol: String, _ title: String, _ line: String) {
        NSSound(named: "Glass")?.play()
        sign?(symbol, title, line)
    }

    // MARK: Timer

    var timerRunning: Bool { data.timerEnd != nil }
    var timerLeft: Double { data.timerEnd.map { max(0, $0.timeIntervalSinceNow) } ?? data.timerLeft ?? 0 }

    func startTimer(minutes: Double) {
        data.timerLength = minutes * 60
        data.timerLeft = nil
        data.timerEnd = Date().addingTimeInterval(minutes * 60)
    }

    func toggleTimer(standard: Int) {
        if data.timerEnd != nil {
            data.timerLeft = timerLeft
            data.timerEnd = nil
        } else if let left = data.timerLeft, left > 0 {
            data.timerEnd = Date().addingTimeInterval(left)
            data.timerLeft = nil
        } else {
            startTimer(minutes: Double(standard))
        }
    }

    func addToTimer(minutes: Double) {
        let left = max(0, timerLeft + minutes * 60)
        data.timerLength = max(data.timerLength, left)
        if data.timerEnd != nil {
            data.timerEnd = left > 0 ? Date().addingTimeInterval(left) : nil
        } else {
            data.timerLeft = left > 0 ? left : nil
            data.timerLength = left
        }
    }

    func stopTimer() {
        data.timerEnd = nil
        data.timerLeft = nil
    }

    // MARK: Focus rounds

    func toggleRound(_ choices: GadgetChoices) {
        if data.roundEnd != nil {
            data.roundEnd = nil
            data.roundIsRest = false
        } else {
            data.roundIsRest = false
            data.roundEnd = Date().addingTimeInterval(Double(choices.focusMinutes) * 60)
        }
    }

    private func roundEnded() {
        let choices = Stage.shared.config.parts.gadgets
        let today = Clock.day(Date())
        if data.roundDay != today {
            data.roundDay = today
            data.rounds = 0
        }
        if data.roundIsRest {
            data.roundEnd = nil
            data.roundIsRest = false
            ring("brain.head.profile", "Rest Is Over", "Start the next round when you are ready.")
        } else {
            data.rounds += 1
            data.roundIsRest = true
            data.roundEnd = Date().addingTimeInterval(Double(choices.restMinutes) * 60)
            ring("cup.and.saucer.fill", "Well Done", "Take \(choices.restMinutes) minutes of rest.")
        }
    }

    // MARK: Stopwatch

    var watchTime: Double { data.watchBefore + (data.watchStart.map { -$0.timeIntervalSinceNow } ?? 0) }

    func toggleWatch() {
        if data.watchStart != nil {
            data.watchBefore = watchTime
            data.watchStart = nil
        } else {
            data.watchStart = Date()
        }
    }

    func resetWatch() {
        data.watchStart = nil
        data.watchBefore = 0
        data.laps = []
    }

    // MARK: Keep awake

    /// 0 minutes means until you switch it off.
    func stayAwake(minutes: Double) {
        sleepAgain()
        let made = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Gimbal keeps this Mac awake" as CFString, &assertion)
        guard made == kIOReturnSuccess else { return }
        awakeUntil = minutes > 0 ? Date().addingTimeInterval(minutes * 60) : Date.distantFuture
        if minutes > 0 { setAlarms() }
    }

    func sleepAgain() {
        if assertion != 0 { IOPMAssertionRelease(assertion) }
        assertion = 0
        awakeUntil = nil
        alarms["awake"]?.invalidate()
        alarms["awake"] = nil
    }

    // MARK: Shelf and colors

    func shelve(_ urls: [URL]) {
        let new = urls.map { $0.path }.filter { !data.shelf.contains($0) }
        data.shelf = Array((new + data.shelf).prefix(40))
    }

    /// Files that were moved or thrown away leave the shelf by themselves.
    var shelf: [URL] {
        data.shelf.filter { FileManager.default.fileExists(atPath: $0) }.map { URL(fileURLWithPath: $0) }
    }

    func pickColor() {
        NSColorSampler().show { [weak self] color in
            guard let self = self, let color = color else { return }
            let hex = color.hex
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("#" + hex, forType: .string)
            self.data.colors = Array(([hex] + self.data.colors.filter { $0 != hex }).prefix(18))
            self.sign?("eyedropper", "#" + hex, "Copied")
        }
    }
}

/// Dates and lengths of time in words.
enum Clock {
    static func day(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func daysUntil(_ day: String) -> Int? {
        guard let there = date(day) else { return nil }
        return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: there).day
    }

    static func time(_ date: Date, zone: TimeZone = .current, long: Bool) -> String {
        var calendar = Calendar.current
        calendar.timeZone = zone
        let hour = calendar.component(.hour, from: date), minute = calendar.component(.minute, from: date)
        if long { return String(format: "%02d:%02d", hour, minute) }
        return String(format: "%d:%02d", (hour + 11) % 12 + 1, minute)
    }

    static func left(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) }
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func words(_ seconds: Double) -> String {
        let m = Int(seconds / 60)
        if m >= 2880 { return "\(m / 1440) Days" }
        if m >= 60 { return "\(m / 60)h \(m % 60)m" }
        return "\(m)m"
    }

    static func bytes(_ value: Double) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var v = value, i = 0
        while v >= 1000 && i < units.count - 1 {
            v /= 1000
            i += 1
        }
        return i < 2 || v >= 100 ? "\(Int(v.rounded())) \(units[i])" : String(format: "%.1f %@", v, units[i])
    }
}

/// Runs one of the Mac's own tools without blocking the screen.
enum Tool {
    static func run(_ path: String, _ arguments: [String], folder: String? = nil, input: URL? = nil, seconds: Double = 8, done: @escaping (String) -> Void) {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            done("")
            return
        }
        DispatchQueue.global(qos: .utility).async {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            if let folder = folder { process.currentDirectoryURL = URL(fileURLWithPath: folder) }
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            process.standardInput = input.flatMap { try? FileHandle(forReadingFrom: $0) } ?? FileHandle.nullDevice
            do { try process.run() } catch {
                DispatchQueue.main.async { done("") }
                return
            }
            let limit = DispatchWorkItem { if process.isRunning { process.terminate() } }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + seconds, execute: limit)
            let output = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            limit.cancel()
            let text = String(decoding: output, as: UTF8.self)
            DispatchQueue.main.async { done(text) }
        }
    }
}
