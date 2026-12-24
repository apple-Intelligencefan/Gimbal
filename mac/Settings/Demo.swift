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
        page("look", .look, height: 1100, wait: 2)
        page("players", .players)
        page("news", .news, height: 1000)
        page("guides", .guides(nil), height: 900)
        for guide in Guides.all { page("guide-" + guide.id, .guides(guide.id), height: 840, wait: 2.8) }
        model.showing = .dock
        page("dock-guide", .part(.dock), height: 900, wait: 2.4)
        model.showing = nil
        page("feedback", .feedback)
        model.unseen = true
        page("apps-new", .apps, height: 900)
        model.unseen = false
        Pictures.save("settings-library", 600, 560, LibrarySheet {}.environmentObject(model))
        // The same window in daylight, and in a color.
        model.config.skin = Skin(mode: .light)
        for (name, place) in [("light-apps", Place.apps), ("light-trackpad", .part(.trackpad)), ("light-widgets", .part(.widgets))] {
            model.place = place
            Pictures.save("settings-" + name, 1060, 900, dark: false, RootView().environmentObject(model).environmentObject(model.tester))
        }
        model.config.skin = Skin(mode: .color, hex: "143B4A")
        page("color-apps", .apps, height: 900)
        model.config.skin = Skin()
        clicks(model)
        page("test", .test)
        page("about", .about)
        model.config.welcomed = false
        page("welcome", .apps, wait: 2.5)
        Pictures.save("settings-welcome-pick", 1060, 720, wait: 2.5, WelcomeView(step: .pick).environmentObject(model).environmentObject(model.tester))
    }

    /// Really clicks on every edge of the pad. A click on Brightness once opened Volume, and that may not come back.
    private static func clicks(_ model: SettingsModel) {
        let size = NSSize(width: 440, height: 275)
        let window = NSWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: size.width, height: size.height), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: PadPicture(fingers: []).frame(width: size.width, height: size.height).environmentObject(model))
        window.orderBack(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        var wrong: [String] = []
        // From the bottom left corner, the way AppKit counts.
        let spots: [(PadPart, CGFloat, CGFloat)] = [(.right, 418, 100), (.left, 22, 100), (.bottom, 220, 24), (.left, 12, 20), (.right, 430, 200), (.left, 30, 200)]
        for (part, x, y) in spots {
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(with: kind, location: NSPoint(x: x, y: y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                     windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                window.sendEvent(event)
                RunLoop.main.run(until: Date().addingTimeInterval(0.08))
            }
            if model.part != part { wrong.append("\(part) at \(Int(x)),\(Int(y)) gave \(model.part)") }
        }
        window.orderOut(nil)
        print(wrong.isEmpty ? "  a click on every edge opens that edge (\(spots.count) clicks)" : "  CLICKS WENT WRONG: \(wrong.joined(separator: "; "))")
    }
}
