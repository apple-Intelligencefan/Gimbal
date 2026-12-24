import AppKit
import SwiftUI

/// The Dock, the notch and the widgets as pictures. Widgets that ask for a permission are left out.
enum PartsDemo {
    static func draw() {
        Probe.shared.pretend(.demo)
        let asks: Set<Gadget> = [.music, .mirror, .upNext, .photos, .containers, .devices]
        let list = Gadget.allCases.filter { !asks.contains($0) }
        for (i, start) in stride(from: 0, to: list.count, by: 15).enumerated() {
            let part = Array(list[start..<min(start + 15, list.count)])
            Pictures.save("widgets-\(i + 1)", 940, 580, wait: 1.5, Stand {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(172), spacing: 10), count: 5), spacing: 10) {
                    ForEach(part) { gadget in card(gadget, .small) }
                }
            })
        }
        Pictures.save("widgets-medium", 1100, 800, wait: 1.5, Stand {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(350), spacing: 10), count: 3), spacing: 10) {
                ForEach([Gadget.digital, .flip, .calendar, .timer, .activity, .battery, .calculator, .countdown, .todo, .moon, .worldClock, .claude]) { card($0, .medium) }
            }
        })
        Pictures.save("widgets-large", 1100, 720, wait: 1.5, Stand {
            HStack(spacing: 14) { ForEach([Gadget.calendar, .yearDots, .claude]) { card($0, .large) } }
        })

        let dock = DockPart()
        dock.model.settings.downloads = false
        // Apple's own apps, so a picture never tells which apps somebody uses.
        dock.model.settings.apps = ["finder", "Safari", "mail", "iCal", "Notes", "Photos", "Music", "Maps", "systempreferences"].map { "com.apple." + $0 }
        dock.model.settings.openApps = false
        dock.model.refresh()
        dock.model.width = 1300
        Pictures.save("dock", 1300, 260, wait: 1.5, Stand { DockView(model: dock.model, part: dock).frame(width: 1300, height: 200) })

        let island = IslandPart()
        island.model.settings.tabs.removeAll { asks.contains($0) }
        island.model.tab = .timer
        Pictures.save("notch-closed", 620, 120, Stand { IslandView(model: island.model, part: island).frame(width: 480, height: 80) })
        island.model.sign = Sign(symbol: "speaker.wave.2.fill", title: "Volume", level: 0.6)
        Pictures.save("notch-sign", 620, 120, Stand { IslandView(model: island.model, part: island).frame(width: 480, height: 80) })
        island.model.sign = nil
        island.model.open = true
        for tab in [Gadget.timer, .battery, .shelf, .colors] {
            island.model.tab = tab
            Pictures.save("notch-\(tab.rawValue)", 620, 340, wait: 1, Stand { IslandView(model: island.model, part: island).frame(width: 480, height: 300) })
        }
        island.model.tab = .timer
        // Everything together, the way your Mac looks with it.
        Pictures.save("desktop", 1440, 810, wait: 2, Stand {
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(WidgetSettings().items) { item in card(item.gadget, item.size).offset(x: item.x, y: item.y) }
                IslandView(model: island.model, part: island).frame(width: 480, height: 300).frame(maxWidth: .infinity, alignment: .top)
                DockView(model: dock.model, part: dock).frame(width: 1440, height: 200).frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(width: 1440, height: 810)
        })
        Pictures.save("windows-grid", 700, 520, Stand { GridView(title: "Safari", done: { _ in }).frame(width: 440, height: 330) })
    }

    /// Really switches the visible apps on, one by one, for a few seconds. A crash then stops the build and not your Mac.
    /// Nothing is saved, Apple's Dock stays, and everything that needs a permission is left out.
    static func trial() {
        Stage.shared.trying = true
        GlassPanel.ghost = true
        func run(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
        // Figures in the menu bar cannot be made invisible, so that one only runs where nobody is looking.
        let alone = ProcessInfo.processInfo.environment["CI"] != nil
        for part in [Part.dock, .island, .widgets] + (alone ? [.menuBar] : []) {
            var config = Config()
            for other in Part.allCases { config.turn(other, on: false) }
            config.add(part)
            config.parts.dock.hideApple = false
            config.parts.dock.downloads = false
            config.parts.dock.gadgets = [.timer, .battery, .clock]
            config.parts.island.volumeSign = false
            config.parts.island.lightSign = false
            config.parts.island.micSign = false
            config.parts.island.tabs = [.timer, .battery, .activity]
            Stage.shared.adopt(config)
            run(1)
            let before = Usage.seconds()
            run(3)
            let used = (Usage.seconds() - before) / 3 * 100
            print(String(format: "  %@: %.0f MB, %.1f%% of one processor core", part.title as NSString, Usage.memory(), used))
        }
        var none = Config()
        for part in Part.allCases { none.turn(part, on: false) }
        Stage.shared.adopt(none)
        run(0.5)
        print(String(format: "  everything off again: %.0f MB", Usage.memory()))
    }

    private static func card(_ gadget: Gadget, _ size: GadgetSize) -> some View {
        GadgetCard(gadget: gadget, size: size)
            .frame(width: CGFloat(size.width), height: CGFloat(size.height))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .glass(round: 26, lift: 8)
    }

    /// One of Gimbal's own wallpapers behind it, so the glass has something to show.
    private struct Stand<Content: View>: View {
        @ViewBuilder let content: () -> Content
        private static var wall: NSImage? {
            Painter.image(WallID(motif: 0, palette: 0, seed: 1), width: 1200, height: 800).map { NSImage(cgImage: $0, size: NSSize(width: 1200, height: 800)) }
        }

        var body: some View {
            ZStack {
                if let wall = Stand.wall { Image(nsImage: wall).resizable().aspectRatio(contentMode: .fill) }
                content()
            }
            .clipped()
        }
    }
}
