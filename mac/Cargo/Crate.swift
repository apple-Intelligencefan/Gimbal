import CryptoKit
import Foundation

/// One thing in a pack: a folder or a file, kept as one tar file, so names, links and rights stay exactly as they were on every kind of disk.
struct Crate: Codable, Equatable, Identifiable {
    enum Group: String, Codable, CaseIterable {
        case made, claude, gimbal, kept, folder
        var title: String {
            switch self {
            case .made: return "Made By Claude"
            case .claude: return "Claude's Own Files"
            case .gimbal: return "Gimbal"
            case .kept: return "What You Marked With Keep"
            case .folder: return "Your Folders"
            }
        }
    }

    var id: Int
    var title: String
    var group: Group
    /// Where it goes on the new Mac. "~" is the home folder.
    var place: String
    /// Its name inside the tar file. "*" is everything in it, for files from different places.
    var inside: String
    var file: String
    var bytes: Int64 = 0
    var sha256 = ""
    /// The script that makes it again, for a project.
    var make: String?
    /// "x86_64" and so on, for an app.
    var chips: [String]?
    /// The title of the project that makes this app.
    var project: String?
    /// What stayed behind, in words.
    var note: String?
}

struct Manifest: Codable, Equatable {
    var version = 1
    var made = Date()
    var home: String
    var chip: String
    var system: String
    var gimbal: String
    var crates: [Crate] = []
    /// Apps to install again, because an app from the internet is better fresh.
    var apps: [String] = []

    static let name = "cargo.json"

    static func read(_ folder: URL) -> Manifest? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let all = try? decoder.decode(Manifest.self, from: data), all.version == 1, all.crates.allSatisfy({ $0.isSound }) else { return nil }
        return all
    }

    func write(_ folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: folder.appendingPathComponent(Manifest.name), options: .atomic)
    }
}

extension Crate {
    private static func isPlain(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/", omittingEmptySubsequences: false).contains { $0 == ".." || $0 == "." || $0.isEmpty }
    }

    /// A pack comes from another computer. It can only name places in the home folder, or one app.
    var isSound: Bool {
        let good: Bool
        if place == "~" {
            good = inside == "*"
        } else if place.hasPrefix("~/") {
            good = Crate.isPlain(String(place.dropFirst(2)))
        } else {
            let rest = place.hasPrefix("/Applications/") ? String(place.dropFirst(14)) : ""
            good = Crate.isPlain(rest) && !rest.contains("/") && rest.hasSuffix(".app")
        }
        return good && Crate.isPlain(inside) && Crate.isPlain(file) && !file.contains("/")
    }

    func target(_ home: URL) -> URL {
        place == "~" ? home : place.hasPrefix("~/") ? home.appendingPathComponent(String(place.dropFirst(2))) : URL(fileURLWithPath: place)
    }

    /// Runs on this chip without help.
    func fits(_ chip: String) -> Bool { chips.map { $0.isEmpty || $0.contains(chip) } ?? true }
}

enum CargoTrouble: LocalizedError {
    case say(String)
    var errorDescription: String? { if case .say(let text) = self { return text } else { return nil } }
}

/// The chip of this Mac, also when this app itself is the Intel version.
enum Chip {
    static let isApple: Bool = {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname("hw.optional.arm64", &value, &size, nil, 0) == 0 && value == 1
    }()
    static let name = isApple ? "arm64" : "x86_64"
    static func title(_ name: String) -> String { name == "arm64" ? "Apple Chip" : (name == "x86_64" ? "Intel" : name) }
}

/// Where the bytes of a crate come from.
enum Source {
    /// A folder to stand in, and a path from there. Leaves out these names.
    case here(URL, String, without: [String])
    /// A program that writes the tar itself, with this text to read. This can be another computer.
    case program(String, [String], Data)
}

enum Packer {
    static let piece = 1 << 20

    /// Writes one tar file, reads it back from the disk and compares. Only then it counts.
    static func fill(_ crate: Crate, from source: Source, in folder: URL, stop: StopSign, news: @escaping (Int64) -> Void) throws -> Crate {
        var crate = crate
        let target = folder.appendingPathComponent(crate.file)
        let tar = Process(), pipe = Pipe()
        let errors = FileManager.default.temporaryDirectory.appendingPathComponent("gimbal-cargo-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: errors.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: errors) }
        tar.standardOutput = pipe
        tar.standardError = try FileHandle(forWritingTo: errors)
        switch source {
        case .here(let base, let path, let without):
            tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
            tar.arguments = ["-cf", "-"] + without.flatMap { ["--exclude", $0] } + ["-C", base.path, "--", path]
            tar.standardInput = FileHandle.nullDevice
        case .program(let program, let words, let text):
            tar.executableURL = URL(fileURLWithPath: program)
            tar.arguments = words
            let into = Pipe()
            tar.standardInput = into
            DispatchQueue.global(qos: .utility).async {
                try? into.fileHandleForWriting.write(contentsOf: text)
                try? into.fileHandleForWriting.close()
            }
        }
        guard FileManager.default.createFile(atPath: target.path, contents: nil) else { throw CargoTrouble.say("Gimbal may not write on this disk.") }
        let out = try FileHandle(forWritingTo: target)
        try tar.run()
        var hash = SHA256()
        var total: Int64 = 0
        // A tar of nothing is only zeros. That is no crate.
        var hasSomething = false
        do {
            while let data = try pipe.fileHandleForReading.read(upToCount: piece), !data.isEmpty {
                if stop.isUp { throw CargoTrouble.say("Stopped.") }
                if !hasSomething { hasSomething = data.contains { $0 != 0 } }
                hash.update(data: data)
                try out.write(contentsOf: data)
                total += Int64(data.count)
                news(total)
            }
            // Ask the disk itself to finish, not only macOS.
            if fcntl(out.fileDescriptor, F_FULLFSYNC) != 0 { try out.synchronize() }
            try out.close()
        } catch {
            tar.terminate()
            try? out.close()
            try? FileManager.default.removeItem(at: target)
            throw error
        }
        tar.waitUntilExit()
        let all = ((try? String(contentsOf: errors, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        let left = all.filter { $0.hasPrefix("left\t") }.map { ($0.dropFirst(5) as Substring).split(separator: "/").last.map(String.init) ?? "" }
        let said = all.filter { !$0.hasPrefix("left\t") && !$0.contains("Removing leading") }
        var notes: [String] = []
        if !left.isEmpty { notes.append("Left out, because \(left.count == 1 ? "it looks like a key" : "they look like keys"): " + left.prefix(4).joined(separator: ", ") + (left.count > 4 ? " and \(left.count - 4) more" : "")) }
        if tar.terminationStatus != 0 {
            // tar goes on when it cannot read one file. That is worth keeping, and worth telling.
            guard hasSomething, !said.isEmpty, tar.terminationReason == .exit, (1...2).contains(tar.terminationStatus) else {
                try? FileManager.default.removeItem(at: target)
                throw CargoTrouble.say("\(crate.title) could not be packed. \(said.last ?? "")")
            }
            let lost = said.filter { !$0.contains("xit delayed from previous errors") && !$0.contains("Exiting with failure status") }
            notes.append("\(lost.count) could not be read: " + lost.prefix(3).joined(separator: "; "))
        }
        guard hasSomething else {
            try? FileManager.default.removeItem(at: target)
            throw CargoTrouble.say("\(crate.title) is empty.")
        }
        crate.note = notes.isEmpty ? nil : notes.joined(separator: ". ")
        crate.bytes = total
        crate.sha256 = text(hash.finalize())
        guard try digest(target, stop: stop) == crate.sha256 else {
            try? FileManager.default.removeItem(at: target)
            throw CargoTrouble.say("\(crate.title) came back different from the disk. Try another disk.")
        }
        return crate
    }

    static func text<D: Sequence>(_ digest: D) -> String where D.Element == UInt8 { digest.map { String(format: "%02x", $0) }.joined() }

    /// Reads from the disk itself, not from what macOS still remembers of it.
    static func digest(_ url: URL, stop: StopSign) throws -> String {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        _ = fcntl(file.fileDescriptor, F_NOCACHE, 1)
        var hash = SHA256()
        while let data = try file.read(upToCount: piece), !data.isEmpty {
            if stop.isUp { throw CargoTrouble.say("Stopped.") }
            hash.update(data: data)
        }
        return text(hash.finalize())
    }
}

/// What unpacking did, in numbers.
struct Landing: Equatable {
    var new = 0
    var same = 0
    /// Two different files with one name. Both are kept.
    var beside = 0
    var trouble: [String] = []

    static func + (a: Landing, b: Landing) -> Landing {
        Landing(new: a.new + b.new, same: a.same + b.same, beside: a.beside + b.beside, trouble: a.trouble + b.trouble)
    }
}

enum Unpacker {
    /// Checks the crate, opens it in an empty folder on the same disk, and brings it home from there.
    static func land(_ crate: Crate, from folder: URL, manifest: Manifest, home: URL, stop: StopSign) throws -> Landing {
        guard crate.isSound else { throw CargoTrouble.say("\(crate.title) wants to go to a place that Gimbal does not allow.") }
        let file = folder.appendingPathComponent(crate.file)
        guard try Packer.digest(file, stop: stop) == crate.sha256 else { throw CargoTrouble.say("\(crate.title) is damaged on this disk. Nothing of it was copied.") }
        let files = FileManager.default
        let room = home.appendingPathComponent("Library/Caches/local.gimbal.cargo/\(UUID().uuidString)")
        try files.createDirectory(at: room, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: room) }
        let tar = Process()
        tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        tar.arguments = ["-xpf", file.path, "-C", room.path]
        tar.standardOutput = FileHandle.nullDevice
        tar.standardError = FileHandle.nullDevice
        try tar.run()
        tar.waitUntilExit()
        let from = crate.inside == "*" ? room : room.appendingPathComponent(crate.inside)
        guard files.fileExists(atPath: from.path) else { throw CargoTrouble.say("\(crate.title) could not be opened.") }
        if crate.place == "~/.claude/projects" { rename(chats: from, old: manifest.home, new: home.path) }
        let target = crate.target(home)
        try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        // An app is one thing: half of the old one and half of the new one does not run.
        if target.pathExtension == "app" && files.fileExists(atPath: target.path) { return Landing(same: 1) }
        return bring(from, to: target)
    }

    /// Claude finds your chats by the name of the folder you worked in. Another user name needs another name there.
    static func rename(chats folder: URL, old: String, new: String) {
        let before = code(old), after = code(new)
        guard before != after else { return }
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where name == before || name.hasPrefix(before + "-") {
            try? FileManager.default.moveItem(at: folder.appendingPathComponent(name), to: folder.appendingPathComponent(after + name.dropFirst(before.count)))
        }
    }

    static func code(_ path: String) -> String { String(path.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }) }

    /// Moves what is not there yet. It never writes over anything.
    static func bring(_ from: URL, to target: URL) -> Landing {
        let files = FileManager.default
        guard exists(target) else {
            do {
                try files.moveItem(at: from, to: target)
                return Landing(new: count(target))
            } catch {
                return Landing(trouble: ["\(target.lastPathComponent): \(error.localizedDescription)"])
            }
        }
        if isFolder(from) && isFolder(target) {
            var all = Landing()
            for name in ((try? files.contentsOfDirectory(atPath: from.path)) ?? []).sorted() {
                all = all + bring(from.appendingPathComponent(name), to: target.appendingPathComponent(name))
            }
            return all
        }
        if target.lastPathComponent == ".DS_Store" || files.contentsEqual(atPath: from.path, andPath: target.path) { return Landing(same: 1) }
        let ext = target.pathExtension, base = ext.isEmpty ? target.lastPathComponent : target.deletingPathExtension().lastPathComponent
        for i in 1...99 {
            let name = base + (i == 1 ? " (From Old Mac)" : " (From Old Mac \(i))") + (ext.isEmpty ? "" : "." + ext)
            let next = target.deletingLastPathComponent().appendingPathComponent(name)
            if exists(next) {
                if files.contentsEqual(atPath: from.path, andPath: next.path) { return Landing(same: 1) }
                continue
            }
            do {
                try files.moveItem(at: from, to: next)
                return Landing(beside: 1)
            } catch {
                return Landing(trouble: ["\(target.lastPathComponent): \(error.localizedDescription)"])
            }
        }
        return Landing(trouble: ["\(target.lastPathComponent) is there too many times already."])
    }

    /// Also true for a link that points nowhere.
    private static func exists(_ url: URL) -> Bool { (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil }

    private static func isFolder(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeDirectory
    }

    private static func count(_ url: URL) -> Int {
        guard isFolder(url), let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey]) else { return 1 }
        var total = 0
        for case let one as URL in walk where (try? one.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true { total += 1 }
        return total
    }
}

/// How to make a project again, so it fits the chip of the new Mac.
enum Again {
    /// The command for a script that Cargo knows.
    static func command(_ make: String) -> String? {
        switch make {
        case "install.sh", "build.sh": return "bash \(make)"
        case "Makefile": return "make clean; make"
        case "Package.swift": return "swift build -c release"
        case "setup.py": return "python3 -m pip install --user ."
        case "package.json": return "npm install"
        case "requirements.txt": return "python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"
        case "Cargo.toml": return "cargo build --release"
        default: return nil
        }
    }

    static func quote(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    /// A small Terminal script. It shows what it is going to do, and only starts after Return.
    static func script(_ title: String, in folder: String, make: String) -> String? {
        guard let command = command(make) else { return nil }
        return """
        #!/bin/bash
        cd \(quote(folder)) || exit 1
        clear
        printf '%s\\n\\n' \(quote("Making \(title) again, so it fits the chip of this Mac."))
        if ! xcode-select -p >/dev/null 2>&1; then
          echo "Apple's free tools are needed first. Click Install in the window that opens, then start this again."
          xcode-select --install
          exit 1
        fi
        printf '%s\\n' \(quote("This will run:  \(command)"))
        printf '%s' "Press Return to start, or type what has to go behind it first: "
        read -r more
        \(command) $more
        echo
        echo "Finished. You can close this window."

        """
    }

    /// What to ask Claude when a project needs more than its own script.
    static func question(_ title: String, _ folder: String, _ make: String?) -> String {
        "The project \(title) in \(folder) comes from my old Intel Mac. This Mac has an Apple chip. " +
            "Look at it, make it run natively on this chip (arm64) instead of through Rosetta, build it again" +
            (make.map { " (it has \($0))" } ?? "") + ", and test that it works. Don't delete anything."
    }
}
