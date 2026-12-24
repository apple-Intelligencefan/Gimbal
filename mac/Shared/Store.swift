import Foundation

/// Reads and writes the one settings file. Nothing ever leaves this Mac.
enum Store {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Gimbal", isDirectory: true)
    }

    static var file: URL { folder.appendingPathComponent("config.json") }

    static func load() -> Config {
        guard let data = try? Data(contentsOf: file) else { return fresh }
        if let config = decode(data) { return config }
        // Keep an unreadable file for rescue instead of overwriting it.
        let stamp = Int(Date().timeIntervalSince1970)
        let spare = folder.appendingPathComponent("config-unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: file, to: spare)
        return Config()
    }

    /// A new Gimbal starts empty. You add the apps you want in the launcher.
    static var fresh: Config {
        var config = Config()
        config.enabled = false
        config.parts.added = []
        return config
    }

    static func save(_ config: Config) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try encode(config).write(to: file, options: .atomic)
        } catch {
            NSLog("Gimbal could not save its settings: \(error.localizedDescription)")
            return
        }
        DistributedNotificationCenter.default().postNotificationName(
            GB.configChanged, object: String(getpid()), userInfo: nil, deliverImmediately: true)
    }

    static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }

    /// Fills in anything an older file does not know about yet, so an update never resets settings.
    static func decode(_ data: Data) -> Config? {
        guard let saved = object(data),
              let blankData = try? JSONEncoder().encode(Config()),
              let blank = object(blankData) else { return nil }
        var merged = merge(blank, saved)
        if let layouts = saved["layouts"] as? [[String: Any]] {
            merged["layouts"] = layouts.map { completeLayout($0["starter"] == nil ? $0.merging(["starter": 0]) { a, _ in a } : $0) }
        }
        guard let full = try? JSONSerialization.data(withJSONObject: merged),
              var config = try? JSONDecoder().decode(Config.self, from: full) else { return nil }
        if !config.layouts.contains(where: { $0.id == PadLayout.everywhereID }) {
            config.layouts.insert(PadLayout.everywhere, at: 0)
        }
        upgrade(&config)
        return config
    }

    /// Gives an older pad the jumps in music and video, once, and only in places that did nothing yet.
    static func upgrade(_ config: inout Config) {
        guard let at = config.layouts.firstIndex(where: { $0.id == PadLayout.everywhereID }), config.layouts[at].starter < 2 else { return }
        let before = config.layouts[at].starter
        config.layouts[at].starter = 2
        // 1.4: a C for Claude, when it is on this Mac and nothing of yours looks like it.
        if let new = StarterShapes.claude, !config.layouts[at].shapes.contains(where: { $0.name == new.name }),
           Recognizer.clash(new.samples, with: config.layouts[at].shapes) == nil { config.layouts[at].shapes.append(new) }
        guard before < 1 else { return }
        if config.layouts[at].bottom.kind == .off { config.layouts[at].bottom = SliderSlot(.seek) }
        for i in config.layouts[at].buttons.indices where config.layouts[at].buttons[i].hold.isEmpty {
            if config.layouts[at].buttons[i].tap.kind == .previousTrack { config.layouts[at].buttons[i].hold = PadAction(.skipBack10) }
            if config.layouts[at].buttons[i].tap.kind == .nextTrack { config.layouts[at].buttons[i].hold = PadAction(.skipAhead10) }
        }
    }

    /// Reads one shared layout file.
    static func decodeLayout(_ data: Data) -> PadLayout? {
        guard let saved = object(data), saved["buttons"] != nil,
              let full = try? JSONSerialization.data(withJSONObject: completeLayout(saved)) else { return nil }
        return try? JSONDecoder().decode(PadLayout.self, from: full)
    }

    private static func completeLayout(_ saved: [String: Any]) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(PadLayout()), let blank = object(data) else { return saved }
        return merge(blank, saved)
    }

    private static func object(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func merge(_ base: [String: Any], _ over: [String: Any]) -> [String: Any] {
        var out = base
        for (key, value) in over {
            if let a = out[key] as? [String: Any], let b = value as? [String: Any] {
                out[key] = merge(a, b)
            } else {
                out[key] = value
            }
        }
        return out
    }
}
