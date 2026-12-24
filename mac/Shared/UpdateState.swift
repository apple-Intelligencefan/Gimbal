import Foundation

/// What the update script wrote down last. The script is packaging/update.sh.
struct UpdateState: Equatable {
    enum Phase: String { case never, current, offline, waiting, building, installing, updated, failed }

    var phase = Phase.never
    var version = ""
    var notes = ""
    var at = Date.distantPast

    static func load() -> UpdateState {
        guard let text = try? String(contentsOf: Store.folder.appendingPathComponent("update-state"), encoding: .utf8) else {
            return UpdateState()
        }
        return read(text)
    }

    static func read(_ text: String) -> UpdateState {
        var state = UpdateState()
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2 else { continue }
            switch parts[0] {
            case "state": state.phase = Phase(rawValue: parts[1]) ?? .never
            case "version": state.version = parts[1]
            case "notes": state.notes = parts[1]
            case "time": state.at = Date(timeIntervalSince1970: Double(parts[1]) ?? 0)
            default: break
            }
        }
        return state
    }

    /// A build that stopped halfway, for example because the Mac was shut down, does not count as busy forever.
    var busy: Bool {
        (phase == .building || phase == .installing) && Date().timeIntervalSince(at) < 1800
    }
}
