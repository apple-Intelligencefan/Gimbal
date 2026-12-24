import AppKit

/// Jumps a few seconds back or ahead in whatever is playing.
///
/// A player that listens to Apple's own scripting is moved directly, also in the background. For everything
/// else, such as a video in a browser, the arrow keys go to the window in front: 5 seconds in almost every player.
enum Media {
    struct Player {
        let id: String
        /// Asks for "playing", the place now, the length in seconds, and moves to `spot`.
        let playing: String
        let place: String
        let length: String
        var whole = false
    }

    /// In this order, when more than one is playing.
    static let players = [
        Player(id: "com.spotify.client", playing: "player state is playing", place: "player position", length: "(duration of current track) / 1000"),
        Player(id: "com.apple.Music", playing: "player state is playing", place: "player position", length: "duration of current track"),
        Player(id: "com.apple.TV", playing: "player state is playing", place: "player position", length: "duration of current track"),
        Player(id: "com.apple.QuickTimePlayerX", playing: "playing of document 1", place: "current time of document 1", length: "duration of document 1"),
        Player(id: "org.videolan.vlc", playing: "playing", place: "current time", length: "duration of current item", whole: true),
    ]

    /// Everything that talks to a player waits here for its turn, because Apple's scripting does one thing at a time.
    static let line = DispatchQueue(label: "local.gimbal.media", qos: .userInitiated)
    private static let lock = NSLock()
    private static var waiting = 0.0
    private static var busy = false
    private static var only: String?

    /// Where the song is after a jump, for a card that shows it. Called on the main thread.
    static var onMove: ((_ player: String, _ place: Double) -> Void)?

    /// Play or pause, the next one and the one before it.
    enum Press { case toggle, next, back }

    /// Without a choice the media key goes to whatever plays. With one, it goes to that app, which opens when it has to.
    static func press(_ press: Press, _ choice: PlayerChoice = .auto) {
        guard let id = choice.app, let words = words(press, choice),
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
            Synth.special(press == .toggle ? 16 : (press == .next ? 17 : 18))
            return
        }
        if isOpen(id) {
            line.async { _ = run("tell application id \"\(id)\"\n\(words)\nend tell") }
        } else if press == .toggle {
            // It opens in the background, and then starts.
            let how = NSWorkspace.OpenConfiguration()
            how.activates = false
            NSWorkspace.shared.openApplication(at: url, configuration: how) { app, _ in
                guard app != nil else { return }
                line.asyncAfter(deadline: .now() + 2.5) { _ = run("tell application id \"\(id)\"\n\(choice == .quicktime ? words : "play")\nend tell") }
            }
        }
    }

    /// What this app calls it. nil when it cannot do it.
    static func words(_ press: Press, _ choice: PlayerChoice) -> String? {
        switch (choice, press) {
        case (.auto, _): return nil
        case (.spotify, .toggle), (.music, .toggle), (.tv, .toggle): return "playpause"
        case (.vlc, .toggle): return "play"
        case (.quicktime, .toggle): return "if (count of documents) > 0 then\ntell document 1\nif playing then\npause\nelse\nplay\nend if\nend tell\nend if"
        case (.quicktime, _): return nil
        case (.vlc, .next): return "next"
        case (.vlc, .back): return "previous"
        case (_, .next): return "next track"
        case (_, .back): return "previous track"
        }
    }

    /// Quick jumps after each other are added up, so a fast finger never makes a queue.
    static func skip(_ seconds: Double, _ choice: PlayerChoice = .auto) {
        lock.lock()
        // Another player than a moment ago: do not add its jumps to the old ones.
        if only != choice.app { waiting = 0 }
        only = choice.app
        waiting += seconds
        let start = !busy
        busy = true
        lock.unlock()
        guard start else { return }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        line.async { work(front) }
    }

    /// To one place in the song, for a click on its line.
    static func go(to spot: Double, in player: String) {
        guard let one = players.first(where: { $0.id == player }), isOpen(player) else { return }
        line.async { report(player, run(script(one, move: "set spot to \(number(spot))", always: true))) }
    }

    private static func work(_ front: String?) {
        while true {
            lock.lock()
            let seconds = waiting
            waiting = 0
            let chosen = only
            if seconds == 0 { busy = false }
            lock.unlock()
            guard seconds != 0 else { return }
            jump(seconds, front, chosen)
        }
    }

    private static func jump(_ seconds: Double, _ front: String?, _ chosen: String?) {
        if let one = players.first(where: { $0.id == chosen }) {
            // The app you chose, also while it is paused, and never the keys for another one.
            if isOpen(one.id) { report(one.id, run(script(one, move: "set spot to spot + (\(number(seconds)))", always: true))) }
            return
        }
        // The player you are looking at also moves while it is paused. Others only when they play.
        let order = players.filter { $0.id == front } + players.filter { $0.id != front }
        for player in order where isOpen(player.id) {
            let answer = run(script(player, move: "set spot to spot + (\(number(seconds)))", always: player.id == front))
            if let place = answer, place >= 0 {
                report(player.id, place)
                return
            }
        }
        // Your own keyboard does the same in a video.
        let key = seconds > 0 ? "right" : "left"
        for _ in 0..<presses(seconds) { Synth.press(key) }
    }

    /// One arrow key is 5 seconds.
    static func presses(_ seconds: Double) -> Int { min(60, max(1, Int((abs(seconds) / 5).rounded()))) }

    /// A point and never a comma, whatever language the Mac speaks.
    static func number(_ value: Double) -> String { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value) }

    /// Answers with the new place, or with -1 when this player does nothing right now.
    static func script(_ player: Player, move: String, always: Bool) -> String {
        """
        tell application id "\(player.id)"
        if \(always ? "true" : player.playing) then
        set spot to \(player.place)
        set most to 0
        try
        set most to (\(player.length)) as real
        end try
        \(move)
        if most > 2 and spot > most - 1 then set spot to most - 1
        if spot < 0 then set spot to 0
        set \(player.place) to spot\(player.whole ? " as integer" : "")
        return spot as real
        end if
        end tell
        return -1.0
        """
    }

    private static func isOpen(_ id: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
    }

    private static func run(_ text: String) -> Double? {
        var failed: NSDictionary?
        let answer = NSAppleScript(source: text)?.executeAndReturnError(&failed)
        if let failed = failed {
            NSLog("Gimbal could not move the player: \(failed[NSAppleScript.errorMessage] ?? failed)")
            return nil
        }
        return answer?.doubleValue
    }

    private static func report(_ player: String, _ place: Double?) {
        guard let place = place, place >= 0 else { return }
        DispatchQueue.main.async { onMove?(player, place) }
    }
}
