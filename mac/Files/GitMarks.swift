import Foundation

/// Asks git which files in a folder changed.
enum GitMarks {
    /// Never /usr/bin/git: without Apple's tools that one opens a window about installing them.
    private static let git: String? = [
        "/Library/Developer/CommandLineTools/usr/bin/git", "/Applications/Xcode.app/Contents/Developer/usr/bin/git",
        "/opt/homebrew/bin/git", "/usr/local/bin/git",
    ].first { FileManager.default.isExecutableFile(atPath: $0) }

    static func root(of folder: URL) -> URL? {
        var at = folder.standardizedFileURL
        while at.path != "/" {
            if FileManager.default.fileExists(atPath: at.appendingPathComponent(".git").path) { return at }
            at = at.deletingLastPathComponent()
        }
        return nil
    }

    /// The settings of a project can name programs that git starts. Gimbal only looks, so such a project gets no marks.
    private static func isPlain(_ root: URL) -> Bool {
        guard let text = try? String(contentsOf: root.appendingPathComponent(".git/config"), encoding: .utf8).lowercased() else { return false }
        return !["fsmonitor", "[filter", "[include", "worktreeconfig", "sshcommand", "[diff"].contains { text.contains($0) }
    }

    static func read(_ folder: URL, done: @escaping (String, [String: String]) -> Void) {
        Walker.line.async {
            guard let git = git, let root = root(of: folder), isPlain(root) else { return }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: git)
            process.arguments = [
                "--no-optional-locks", "-c", "core.fsmonitor=false", "-C", root.path, "status", "--porcelain=v1", "-z", "--branch",
                "--ignore-submodules=all", "--untracked-files=normal",
            ]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            process.standardInput = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return }

            let here = folder.standardizedFileURL.path
            var branch = ""
            var marks: [String: String] = [:]
            var skip = false
            for part in String(decoding: data, as: UTF8.self).split(separator: "\0") {
                if skip {
                    skip = false
                    continue
                }
                if part.hasPrefix("## ") {
                    branch = String(part.dropFirst(3)).components(separatedBy: "...")[0]
                    continue
                }
                guard part.count > 3 else { continue }
                let code = part.prefix(2)
                // A renamed file is followed by its old name.
                skip = code.contains("R") || code.contains("C")
                let path = root.path + "/" + part.dropFirst(3)
                guard path.hasPrefix(here + "/") else { continue }
                let rest = path.dropFirst(here.count + 1).split(separator: "/")
                guard let first = rest.first else { continue }
                let letter = code == "??" ? "N" : (code.contains("D") ? "D" : (code.contains("U") ? "!" : (code.contains("A") ? "A" : "M")))
                marks[String(first)] = rest.count > 1 ? "•" : letter
            }
            DispatchQueue.main.async { done(branch, marks) }
        }
    }
}
