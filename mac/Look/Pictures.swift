import AppKit
import SwiftUI

/// Draws a screen to a file, so the design can be looked at without clicking through everything.
/// Only used while building: "Gimbal Settings" --pictures <folder>
enum Pictures {
    static var folder: String? {
        let words = CommandLine.arguments
        guard let i = words.firstIndex(of: "--pictures"), i + 1 < words.count else { return nil }
        return words[i + 1]
    }

    static func save<V: View>(_ name: String, _ width: CGFloat, _ height: CGFloat, wait: Double = 0.7, dark: Bool = true, _ view: V) {
        guard let folder = folder else { return }
        let host = NSHostingView(rootView: view.frame(width: width, height: height).environment(\.colorScheme, dark ? .dark : .light))
        // Far outside every display.
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: width, height: height), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = Palette.ink
        window.contentView = host
        window.orderBack(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(wait))
        host.layoutSubtreeIfNeeded()
        if let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: image)
            let data = image.representation(using: .jpeg, properties: [.compressionFactor: 0.82])
            try? data?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".jpg"))
        }
        window.orderOut(nil)
        window.contentView = nil
    }
}
