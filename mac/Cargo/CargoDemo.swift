import AppKit
import SwiftUI

/// Cargo as pictures, with a home folder that only exists for the picture.
enum CargoDemo {
    static func draw() {
        let files = FileManager.default
        let lab = files.temporaryDirectory.appendingPathComponent("gimbal-cargo-\(UUID().uuidString)").appendingPathComponent("sam")
        for (name, size) in [("Desktop/Launch Plan.pdf", 420_000), ("Documents/School/Physics.docx", 88_000), ("Downloads/Some App.dmg", 4_200_000), ("Library/Caches/com.example.player/data", 900_000),
                             ("Pictures/Moon.heic", 3_100_000), (".claude/CLAUDE.md", 2000), (".ssh/id_ed25519", 400), (".zshrc", 900), ("rocket-clock/README.md", 3000), ("Movies/Static Fire.mov", 6_400_000)] {
            let url = lab.appendingPathComponent(name)
            try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(count: size).write(to: url)
        }
        let atlas = Atlas(home: lab.path, appName: { ["com.example.player": "Player"][$0] })
        func day(_ ago: Double) -> Date { Date().addingTimeInterval(-ago * 86400) }
        func thing(_ place: String, _ size: Int64, _ ago: Double, folder: Bool = false) -> Thing {
            let url = lab.appendingPathComponent(place)
            return Thing(url, isFolder: folder, size: size, date: day(ago), purpose: atlas.about(url.path, isFolder: folder))
        }
        let gb: Int64 = 1_000_000_000
        var survey = Survey()
        survey.totals = [.yours: 118 * gb, .app: 41 * gb, .remake: 23 * gb, .claude: 6 * gb, .important: 12 * gb, .leftover: 9 * gb, .system: 17 * gb]
        survey.files = 412_806
        survey.back = [thing("Library/Caches/com.example.player", 5 * gb, 2, folder: true), thing("Downloads/Some App.dmg", 2 * gb, 300), thing(".npm", 3 * gb, 40, folder: true), thing("Downloads/Printer.pkg", gb / 4, 500), thing("Library/Developer/Xcode/DerivedData", 11 * gb, 12, folder: true)]
        survey.old = [thing("Movies/Static Fire.mov", 3 * gb, 620), thing("Documents/Old School Work.zip", gb, 480)]
        survey.big = survey.old + survey.back
        survey.closed = ["Mail", "Photos", "iCloud Drive"]
        func project(_ name: String, _ files: Int, _ bytes: Int64, _ ago: Double, _ title: String, make: String?, far: Bool = false) -> Project {
            Project(folder: far ? "/home/sam/\(name)" : lab.appendingPathComponent(name).path, files: files, bytes: bytes, date: day(ago), make: make, title: title, far: far)
        }
        let here = ClaudeMade(projects: [project("rocket-clock", 24, 1_900_000, 3, "Rocket Clock", make: "build.sh"), project("tree-lights", 9, 88_000, 20, "Lights that follow the music", make: "install.sh")], loose: [(lab.appendingPathComponent("rename-photos.sh").path, 2100, day(9))])
        let there = ClaudeMade(projects: [project("mission-control", 210, 88_000_000, 1, "Mission Control", make: "package.json", far: true), project("printer-helper", 14, 640_000, 33, "", make: nil, far: true)])
        var notes = CargoNotes()
        notes.kept = ["~/Documents/School"]
        let model = CargoModel(example: lab)
        model.pretend(survey: survey, here: here, there: there, notes: notes)
        func save(_ name: String, wait: Double = 0.7) { Pictures.save(name, 1140, 740, wait: wait, CargoRoot().environmentObject(model)) }
        save("cargo")
        model.enter(lab)
        save("cargo-files", wait: 2)
        model.go(.big)
        model.pretend(rows: survey.back + survey.old, choose: 4)
        model.sweeping = true
        save("cargo-glide", wait: 1)
        model.sweeping = false
        model.askTrash()
        save("cargo-review")
        model.review = nil
        model.go(.made)
        save("cargo-made", wait: 1)
        func crate(_ id: Int, _ title: String, _ group: Crate.Group, _ bytes: Int64, make: String? = nil, chips: [String]? = nil, project: String? = nil) -> Crate {
            Crate(id: id, title: title, group: group, place: "~/" + title, inside: title, file: "\(id).tar", bytes: bytes, sha256: "", make: make, chips: chips, project: project)
        }
        let crates = [crate(1, "Tree Lights", .made, 900_000, chips: ["x86_64"], project: "tree-lights"), crate(2, "tree-lights", .made, 88_000, make: "install.sh"), crate(3, "rocket-clock", .made, 1_900_000, make: "build.sh"),
                      crate(4, "Chats And Memory", .claude, 410_000_000), crate(5, "Skills, Instructions And Settings", .claude, 3_000_000), crate(6, "Gimbal And Its Settings", .gimbal, 40_000), crate(7, "School", .kept, 2 * gb), crate(8, "Documents", .folder, 9 * gb)]
        model.wishes = crates.map { one in
            Wish(id: "\(one.id)", group: one.group, title: one.title, line: ["An app, for Intel. Made in tree-lights", "Lights that follow the music", "Rocket Clock", "Every chat, and what Claude remembers about you", "Skills, commands, mods, plugins and your own rules", "Gimbal itself, for Intel and Apple chips, and how you set it up", "~/Documents/School", "Your documents."][one.id - 1], on: one.id != 7, bytes: one.bytes, places: [one.place], crate: one, source: { _ in nil })
        }
        model.go(.pack)
        save("cargo-pack")
        var manifest = Manifest(home: "/Users/sam", chip: Chip.isApple ? "x86_64" : "arm64", system: "", gimbal: GB.version, crates: crates, apps: ["Music Player", "Photo Editor (App Store)", "Chat"])
        manifest.made = day(1)
        model.pretend(found: manifest, landed: [2: Landing(new: 9), 3: Landing(new: 22, same: 2), 4: Landing(new: 310, beside: 1)])
        model.go(.unpack)
        save("cargo-unpack")
        try? files.removeItem(at: lab.deletingLastPathComponent())
    }
}
