import Foundation

/// What changed in every version. The settings show it, and the notification after an update takes its first lines.
enum News {
    struct Item: Identifiable {
        let symbol: String
        let title: String
        let line: String
        var id: String { title }
    }

    struct Release: Identifiable {
        let version: String
        let day: String
        let items: [Item]
        var id: String { version }
    }

    static let all: [Release] = [
        Release(version: "1.4.3", day: "25 December 2026", items: [
            Item(symbol: "speedometer", title: "This Window Is Quick Again", line: "The moving background made it slow. It takes far less now, and scrolling never waits for it."),
            Item(symbol: "arrow.down.right.and.arrow.up.left", title: "Color Scan Says Closer", line: "Held too far away, the light in your room mixes in and the color is wrong. Now it asks you to come closer first."),
        ]),
        Release(version: "1.4.2", day: "25 December 2026", items: [
            Item(symbol: "checkmark.seal.fill", title: "A New License", line: "Gimbal stays free to use. Changing it or publishing copies is not allowed. The rules are on its GitHub page."),
        ]),
        Release(version: "1.4.1", day: "25 December 2026", items: [
            Item(symbol: "sensor.fill", title: "A New Way To Measure", line: "The colors were far off. A Mac with a color sensor now measures the light itself, with the camera off. It learns white paper once."),
            Item(symbol: "doc.fill", title: "White Paper Behind It", line: "A Mac without that sensor uses the camera, and compares the color with the white paper around it."),
            Item(symbol: "sun.max.fill", title: "Your Screen Comes Back", line: "Brightness, Night Shift and True Tone are put back the way you had them after a scan."),
            Item(symbol: "info.circle.fill", title: "It Tells You Which", line: "Color Scan says if your Mac has the sensor, and how to hold things for it."),
        ]),
        Release(version: "1.4.0", day: "25 December 2026", items: [
            Item(symbol: "camera.filters", title: "Color Scan", line: "A new app. Hold something up to the camera, and its color flows out of the notch or the camera over your whole screen. The code is on your clipboard at once."),
            Item(symbol: "sun.max.fill", title: "Brightness Is Brightness", line: "The left edge of the trackpad turned the volume. Now it really turns the brightness, and the notch also sees the Touch Bar."),
            Item(symbol: "graduationcap.fill", title: "Tutorials", line: "Every app shows you how it works, one step at a time with a moving picture. Press How It Works in its tab."),
            Item(symbol: "photo.fill", title: "720 Wallpapers", line: "Twenty new drawings, from a night city to a galaxy, in 24 colors. And Draw New Ones never runs out."),
            Item(symbol: "wand.and.stars", title: "It All Moves", line: "Twelve backgrounds for this window, smoother animations everywhere, and small taps in the trackpad when something clicks into place."),
            Item(symbol: "scribble.variable", title: "Draw To Open", line: "Draw a C and Claude opens. 36 drawings are ready, the closest one wins, and it runs when you let go of the key."),
            Item(symbol: "dock.rectangle", title: "One Dock At A Time", line: "Apple's Dock is away before Gimbal's comes, and stays away."),
            Item(symbol: "square.grid.2x2.fill", title: "Arrange Your Desktop", line: "Drag the widgets around on a small map, change their size, or turn one into another."),
            Item(symbol: "music.note", title: "Your Music App", line: "Choose Spotify, Apple Music or another app for play and skip. For everything, or for one button."),
            Item(symbol: "circle.lefthalf.filled", title: "Light, Dark Or A Color", line: "For all of Gimbal, or different for every app in it."),
            Item(symbol: "sparkles", title: "What's New", line: "This list, and one quiet notification when a new version is there."),
            Item(symbol: "bubble.left.fill", title: "Feedback", line: "Tell what you think, right from this window."),
        ]),
        Release(version: "1.3", day: "24 December 2026", items: [
            Item(symbol: "goforward.10", title: "Skip In A Song", line: "5 or 10 seconds back or ahead in Spotify, Apple Music and videos."),
            Item(symbol: "shippingbox.fill", title: "Cargo", line: "Says what every file is for, cleans up, and packs everything for a new Mac."),
            Item(symbol: "sparkles", title: "AI Usage", line: "Your Claude limits, tokens and running chats in a widget."),
            Item(symbol: "circle", title: "Circles Work", line: "Drawings show live under your finger, and a crooked circle is a circle too."),
        ]),
    ]

    static var newest: Release? { all.first }

    private static var file: URL { Store.shared("news-seen") }

    /// Only after an update. Someone who just installed Gimbal has nothing to catch up on.
    static func unseen(welcomed: Bool, version: String = GB.version) -> Bool {
        if let seen = try? String(contentsOf: file, encoding: .utf8) { return seen != version }
        if !welcomed { saw() }
        return welcomed
    }

    static func saw() {
        try? FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
        try? GB.version.write(to: file, atomically: true, encoding: .utf8)
    }
}

/// Feedback goes to a page on GitHub that you still have to send yourself.
enum Feedback {
    static let repo = "apple-Intelligencefan/Gimbal"
    static let folder = URL(string: "https://github.com/\(repo)/tree/feedback/feedback")!

    enum Kind: String, CaseIterable, Identifiable {
        case idea = "Idea", problem = "Problem", compliment = "Compliment"
        var id: String { rawValue }
    }

    /// Opens the page with everything filled in. Nothing is sent before you press the button there.
    static func link(_ kind: Kind, _ title: String, _ text: String, details: String) -> URL? {
        var page = URLComponents(string: "https://github.com/\(repo)/issues/new")
        let body = String(text.prefix(4000)) + (details.isEmpty ? "" : "\n\n---\n" + details)
        // URLComponents leaves a + alone, and a website reads that as a space.
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        func clean(_ words: String) -> String { words.addingPercentEncoding(withAllowedCharacters: safe) ?? "" }
        page?.percentEncodedQuery = "title=" + clean("\(kind.rawValue): \(title.prefix(120))") + "&body=" + clean(body)
        return page?.url
    }

    /// Only what helps to find a problem. No name, and nothing about your files.
    static var details: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(arm64)
        let chip = "Apple chip"
        #else
        let chip = "Intel"
        #endif
        return "Gimbal \(GB.version), macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion), \(chip)"
    }
}
