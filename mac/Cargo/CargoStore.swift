import Foundation

/// What Cargo remembers: what you want to keep, and what is safe in a pack.
struct CargoNotes: Codable, Equatable {
    struct Pack: Codable, Equatable, Identifiable {
        var id: String { place }
        var place: String
        var date: Date
        var bytes: Int64
        /// The places in it, with "~" for the home folder.
        var holds: [String]
    }

    var kept: [String] = []
    var packs: [Pack] = []

    static var file: URL { Store.folder.appendingPathComponent("cargo.json") }

    static func load(_ file: URL = CargoNotes.file) -> CargoNotes {
        guard let data = try? Data(contentsOf: file) else { return CargoNotes() }
        return (try? JSONDecoder().decode(CargoNotes.self, from: data)) ?? CargoNotes()
    }

    func save(_ file: URL = CargoNotes.file) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(self) { try? data.write(to: file, options: .atomic) }
    }

    /// This, or a folder around it, has your Keep mark. A folder with something kept inside stays too.
    func keeps(_ place: String) -> Bool { kept.contains { place == $0 || place.hasPrefix($0 + "/") || $0.hasPrefix(place + "/") } }

    func isPacked(_ place: String) -> Bool { packs.contains { $0.holds.contains { place == $0 || place.hasPrefix($0 + "/") } } }
}
