import AppKit

/// Everything that changes files. It never writes over a file and never deletes: away means the Trash.
final class FileJobs: ObservableObject {
    static let shared = FileJobs()

    private struct Step {
        let now: URL
        /// nil for a copy: undoing it moves the copy to the Trash.
        let before: URL?
    }

    @Published var message: String?
    @Published private(set) var busy: String?
    @Published private(set) var canUndo = false
    private var past: [(String, [Step])] = [] { didSet { canUndo = !past.isEmpty } }
    private let line = DispatchQueue(label: "local.gimbal.files.jobs", qos: .userInitiated)
    private let files = FileManager.default

    /// The same name with a number behind it, when it is taken.
    func free(_ url: URL) -> URL {
        guard files.fileExists(atPath: url.path) else { return url }
        let folder = url.deletingLastPathComponent(), ext = url.pathExtension
        let base = ext.isEmpty ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
        for i in 2...9999 {
            let new = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(i)" : "\(base) \(i).\(ext)")
            if !files.fileExists(atPath: new.path) { return new }
        }
        return folder.appendingPathComponent("\(base) \(UUID().uuidString).\(ext)")
    }

    private func run(_ name: String, _ busyText: String, _ work: @escaping () -> ([Step], String?), then: (([URL]) -> Void)? = nil) {
        busy = busyText
        line.async {
            let (steps, trouble) = work()
            DispatchQueue.main.async {
                self.busy = nil
                if !steps.isEmpty {
                    self.past.append((name, steps))
                    if self.past.count > 30 { self.past.removeFirst() }
                }
                if let trouble = trouble { self.message = trouble }
                then?(steps.map { $0.now })
            }
        }
    }

    func trash(_ urls: [URL], then: (() -> Void)? = nil) {
        guard !urls.isEmpty else { return }
        run("Move To Trash", "Moving to the Trash", {
            var steps: [Step] = []
            var left: [String] = []
            for url in urls {
                var now: NSURL?
                do {
                    try self.files.trashItem(at: url, resultingItemURL: &now)
                    if let now = now as URL? { steps.append(Step(now: now, before: url)) }
                } catch {
                    left.append(url.lastPathComponent)
                }
            }
            guard !left.isEmpty else { return (steps, "\(urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) items") moved to the Trash.") }
            return (steps, "Left alone, because it cannot go to the Trash: \(left.prefix(3).joined(separator: ", "))\(left.count > 3 ? " and more" : "")")
        }, then: { _ in then?() })
    }

    func bring(_ urls: [URL], to folder: URL, move: Bool, then: (([URL]) -> Void)? = nil) {
        guard !urls.isEmpty else { return }
        run(move ? "Move" : "Copy", move ? "Moving" : "Copying", {
            var steps: [Step] = []
            var trouble: String?
            for url in urls {
                let from = url.standardizedFileURL, into = folder.standardizedFileURL
                if move && from.deletingLastPathComponent().path == into.path { continue }
                if into.path == from.path || into.path.hasPrefix(from.path + "/") {
                    trouble = "\(from.lastPathComponent) cannot go inside itself."
                    continue
                }
                let new = self.free(into.appendingPathComponent(from.lastPathComponent))
                do {
                    if move { try self.files.moveItem(at: from, to: new) } else { try self.files.copyItem(at: from, to: new) }
                    steps.append(Step(now: new, before: move ? from : nil))
                } catch {
                    trouble = "\(from.lastPathComponent): \(error.localizedDescription)"
                }
            }
            return (steps, trouble)
        }, then: then)
    }

    func newFolder(in folder: URL, then: @escaping (URL) -> Void) {
        let new = free(folder.appendingPathComponent("New Folder"))
        do {
            try files.createDirectory(at: new, withIntermediateDirectories: false)
            past.append(("New Folder", [Step(now: new, before: nil)]))
            then(new)
        } catch {
            message = error.localizedDescription
        }
    }

    /// What is wrong with a name, or nil.
    static func trouble(_ name: String) -> String? {
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return "A name cannot be empty." }
        if name.contains("/") || name.contains(":") { return "A name cannot have / or : in it." }
        if name == "." || name == ".." { return "That name is taken by macOS." }
        return name.utf8.count > 250 ? "That name is too long." : nil
    }

    func rename(_ url: URL, to name: String, then: ((URL) -> Void)? = nil) {
        guard name != url.lastPathComponent else { return }
        if let wrong = FileJobs.trouble(name) {
            message = wrong
            return
        }
        let new = url.deletingLastPathComponent().appendingPathComponent(name)
        // Only other capitals is the same file on most Macs.
        let same = new.path.lowercased() == url.path.lowercased()
        if !same && files.fileExists(atPath: new.path) {
            message = "\(name) is already there."
            return
        }
        do {
            try files.moveItem(at: url, to: new)
            past.append(("Rename", [Step(now: new, before: url)]))
            then?(new)
        } catch {
            message = error.localizedDescription
        }
    }

    /// Renames many files in two rounds, so names can trade places. If one fails, all go back.
    func renameAll(_ pairs: [(URL, String)], then: @escaping () -> Void) {
        run("Rename", "Renaming", {
            var middle: [(URL, URL, String)] = []
            var steps: [Step] = []
            func back() {
                for step in steps.reversed() { if let old = step.before { try? self.files.moveItem(at: step.now, to: old) } }
                for (temp, old, _) in middle.dropFirst(steps.count) { try? self.files.moveItem(at: temp, to: old) }
            }
            do {
                for (url, name) in pairs where name != url.lastPathComponent {
                    let temp = url.deletingLastPathComponent().appendingPathComponent(".gimbal-\(UUID().uuidString)")
                    try self.files.moveItem(at: url, to: temp)
                    middle.append((temp, url, name))
                }
                for (temp, old, name) in middle {
                    let new = old.deletingLastPathComponent().appendingPathComponent(name)
                    try self.files.moveItem(at: temp, to: new)
                    steps.append(Step(now: new, before: old))
                }
                return (steps, "\(steps.count) names changed.")
            } catch {
                back()
                return ([], "Nothing was renamed: \(error.localizedDescription)")
            }
        }, then: { _ in then() })
    }

    /// A zip next to the files, made by macOS itself.
    func zip(_ urls: [URL], in folder: URL, then: @escaping () -> Void) {
        guard !urls.isEmpty else { return }
        let name = urls.count == 1 ? urls[0].deletingPathExtension().lastPathComponent : "Archive"
        let target = free(folder.appendingPathComponent(name + ".zip"))
        run("Zip", "Making a zip", {
            let process = Process()
            process.currentDirectoryURL = folder
            if urls.count == 1 {
                process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", urls[0].path, target.path]
            } else {
                process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
                process.arguments = ["-r", "-q", "-y", target.path] + urls.map { "./" + $0.lastPathComponent }
            }
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return ([], "The zip could not be made.") }
            process.waitUntilExit()
            return process.terminationStatus == 0 ? ([Step(now: target, before: nil)], "\(target.lastPathComponent) is ready.") : ([], "The zip could not be made.")
        }, then: { _ in then() })
    }

    func undo(then: @escaping () -> Void) {
        guard busy == nil, let (name, steps) = past.popLast() else { return }
        busy = "Undoing"
        line.async {
            var left = 0
            var aside: [(temp: URL, step: Step, old: URL)] = []
            for step in steps {
                if let old = step.before {
                    // All of them step aside first, because names can have traded places.
                    let temp = step.now.deletingLastPathComponent().appendingPathComponent(".gimbal-\(UUID().uuidString)")
                    if (try? self.files.moveItem(at: step.now, to: temp)) != nil { aside.append((temp, step, old)) } else { left += 1 }
                } else if (try? self.files.trashItem(at: step.now, resultingItemURL: nil)) == nil {
                    left += 1
                }
            }
            for one in aside {
                // moveItem never writes over a file. When the old place is taken, the file stays where it was.
                if (try? self.files.moveItem(at: one.temp, to: one.old)) == nil {
                    try? self.files.moveItem(at: one.temp, to: self.free(one.step.now))
                    left += 1
                }
            }
            DispatchQueue.main.async {
                self.busy = nil
                self.message = left == 0 ? "Undone: \(name)." : "\(left) items could not go back."
                then()
            }
        }
    }
}
