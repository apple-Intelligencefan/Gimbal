import AppKit
import SwiftUI

/// Every page of the settings as a picture, with example choices that are never saved.
enum Demo {
    static func draw() {
        var config = Config()
        config.welcomed = true
        for part in [Part.trackpad, .dock, .island, .widgets, .windows] { config.add(part) }
        config.turn(.windows, on: false)
        let model = SettingsModel(demo: config)
        model.status.running = true
        model.status.trusted = true
        model.status.memory = 8
        model.status.uptime = 1000
        model.status.cpu = 0.3
        model.parts.on = [.dock, .island, .widgets]
        func page(_ name: String, _ place: Place, height: CGFloat = 720, wait: Double = 0.7) {
            model.place = place
            Pictures.save("settings-" + name, 1060, height, wait: wait, RootView().environmentObject(model).environmentObject(model.tester))
        }
        page("apps", .apps, height: 900)
        for part in Part.allCases { page(part.rawValue, .part(part), height: 1100, wait: part == .wallpapers ? 6 : 0.7) }
        for one in Page.trackpad where one != .pad {
            model.page = one
            page("trackpad-" + one.rawValue.lowercased().replacingOccurrences(of: " ", with: "-"), .part(.trackpad))
        }
        page("look", .look, wait: 2)
        page("test", .test)
        page("about", .about)
        model.config.welcomed = false
        page("welcome", .apps, wait: 2.5)
        Pictures.save("settings-welcome-pick", 1060, 720, wait: 2.5, WelcomeView(step: .pick).environmentObject(model).environmentObject(model.tester))
    }
}
