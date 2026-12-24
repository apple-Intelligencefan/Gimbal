import AppKit
import SwiftUI

/// The file browser as pictures, in an example folder of its own.
enum FilesDemo {
    static func draw() {
        let files = FileManager.default
        let lab = files.temporaryDirectory.appendingPathComponent("gimbal-pictures-\(UUID().uuidString)").appendingPathComponent("Rocket Project")
        for (name, size) in [("Engines/raptor.txt", 90_000), ("Engines/merlin.txt", 30_000), ("Photos/launch.txt", 240_000), ("Notes.txt", 1200), ("Plan.md", 3400), ("Budget.csv", 8000), ("Flight Data.json", 52_000)] {
            let url = lab.appendingPathComponent(name)
            try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(count: size).write(to: url)
        }
        let model = FilesModel(example: lab)
        Pictures.save("files", 1120, 700, wait: 2, FilesRoot().environmentObject(model))
        model.palette = true
        Pictures.save("files-palette", 1120, 700, FilesRoot().environmentObject(model))
        model.palette = false
        model.tool = .disk(lab)
        Pictures.save("files-disk", 1120, 700, wait: 1.5, FilesRoot().environmentObject(model))
        model.tool = .rename(model.pane.items.filter { !$0.isFolder })
        Pictures.save("files-rename", 1120, 700, FilesRoot().environmentObject(model))
        try? files.removeItem(at: lab.deletingLastPathComponent())
    }
}
