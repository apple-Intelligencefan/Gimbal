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
        Release(version: "1.4.0", day: "25 December 2026", items: [
            Item(symbol: "camera.filters", title: "Color Scan", line: "A new app. Hold something up to the camera, and its color flows over your whole screen. The code is on your clipboard at once."),
            Item(symbol: "scribble.variable", title: "Draw To Open", line: "Draw a C and Claude opens. 36 drawings are ready, the closest one wins, and it runs when you let go of the key."),
            Item(symbol: "sun.max.fill", title: "Brightness Is Brightness", line: "In the picture of the trackpad, a click on the left edge could land on Volume. Now every edge is its own."),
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
