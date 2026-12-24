import Foundation

/// Tells the test page what the app just noticed. Silent, and free, unless that page is open.
///
/// It only ever sends. Other programs cannot use it to make Gimbal press keys or open things.
enum Reporter {
    private static var until = Date.distantPast
    private static var live = false

    /// The test page repeats its message every two seconds, so this ends by itself if that app stops.
    static func listen(on: Bool, live wantsLive: Bool) {
        until = on ? Date().addingTimeInterval(8) : .distantPast
        live = wantsLive
    }

    static var testing: Bool { until > Date() }

    /// During a test, actions are only named, unless the user asked to run them for real.
    static var runsActions: Bool { !testing || live }

    static func say(_ what: String, _ info: [String: String] = [:]) {
        guard testing else { return }
        var all = info
        all["what"] = what
        DistributedNotificationCenter.default().postNotificationName(
            GB.event, object: nil, userInfo: all, deliverImmediately: true)
    }
}

/// Only in a build for your own Mac: the last drawings that were not recognized, so its maker can see why. Never in the public one.
enum Misses {
    private static let file = Store.folder.appendingPathComponent("misses.txt")

    static func keep(_ stroke: [Pt]) {
        guard !GB.updateHost.isEmpty, !GB.updateHost.hasPrefix("github:"), !Reporter.testing else { return }
        let line = Recognizer.resample(stroke).map { String(format: "%.3f,%.3f", $0.x, $0.y) }.joined(separator: " ")
        DispatchQueue.global(qos: .utility).async {
            let old = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").suffix(29).map(String.init) ?? []
            try? (old + [line]).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        }
    }
}
