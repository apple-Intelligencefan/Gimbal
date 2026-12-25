import SwiftUI

/// Pictures of every screen, without a camera.
enum ColorsDemo {
    static func draw() {
        let model = ColorsModel(pretend: true)
        for hex in ["E0452B", "2C8C6A", "F2B632", "3A62C9", "D98A5B", "8E3FA8"].reversed() { _ = model.book.add(hex) }
        func save(_ name: String, wait: Double = 0.6) { Pictures.save(name, 1440, 900, wait: wait, ColorsRoot().environmentObject(model)) }
        model.stage = .aiming
        model.moment = .waiting
        model.live = Tint(hex: "E9E2DA")!
        save("colors-aim")
        model.live = Tint(hex: "E0452B")!
        model.moment = .holding(0.62)
        save("colors-hold")
        model.moment = .noPaper
        save("colors-paper-please")
        model.gauge = .sensor
        model.moment = .waiting
        save("colors-sensor")
        model.moment = .tooFar
        save("colors-closer")
        model.moment = .waiting
        model.learning = true
        save("colors-sensor-learn")
        model.learning = false
        model.moment = .holding(0.62)
        model.lamp = .black
        save("colors-sensor-dark")
        model.lamp = .white
        model.stage = .hello
        save("colors-hello-sensor", wait: 1.2)
        model.gauge = .camera
        save("colors-hello-camera", wait: 1.2)
        model.stage = .aiming
        // Every kind of Mac.
        for (name, crown) in [("notch", Crown.notch(width: 200, height: 37)), ("island", Crown.island(width: 190, height: 24)), ("away", Crown.away(name: "HD Pro Webcam"))] {
            model.crown = crown
            model.stage = .aiming
            save("colors-hold-" + name)
        }
        model.crown = .notch(width: 200, height: 37)
        model.tint = Tint(hex: "E0452B")!
        model.stage = .pouring
        model.pour = .liquid
        model.pouredAt = Date().addingTimeInterval(-0.25)
        save("colors-flow-notch", wait: 0.4)
        model.crown = .island(width: 190, height: 24)
        model.stage = .result
        model.message = "#E0452B is copied."
        save("colors-copied-island")
        model.message = nil
        model.crown = .webcam
        model.tint = Tint(hex: "E0452B")!
        for kind in [Pour.liquid, .dots, .rings] {
            Pictures.save("colors-pour-\(kind.rawValue)", 1440, 900, ZStack {
                Color.white
                PourView(tint: model.tint, kind: kind, from: Date(), frozen: 0.52)
            })
        }
        model.stage = .result
        save("colors-result")
        model.tint = Tint(hex: "F2B632")!
        model.openTuning()
        save("colors-light")
        model.stage = .denied
        save("colors-denied")
        for paper in ColorsModel.Paper.allCases {
            guard let folder = Pictures.folder, let data = Sheets.wallpaper(Tint(hex: "E0452B")!, paper, 960, 600) else { continue }
            try? data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("colors-paper-\(paper.id.lowercased().replacingOccurrences(of: " ", with: "-")).png"))
        }
    }
}
