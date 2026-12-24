import AppKit
import SwiftUI

/// What Music or Spotify plays. Both apps announce every change themselves, so Gimbal never has to ask.
final class Music: ObservableObject {
    static let shared = Music()

    struct Track: Equatable {
        var app: String
        var title: String
        var artist: String
        var album: String
        var length: Double
        var playing: Bool
        /// The place in the song at `seen`.
        var place: Double
        var seen: Date

        func now(_ date: Date = Date()) -> Double {
            let extra = playing ? date.timeIntervalSince(seen) : 0
            return min(length > 0 ? length : .infinity, max(0, place + extra))
        }
    }

    @Published private(set) var track: Track?
    @Published private(set) var cover: NSImage?
    private var coverOf = ""
    private var choice: PlayerChoice { Stage.shared.config.players.forCards }

    init() {
        // The players only tell about a new song or a pause, so Gimbal remembers its own jumps.
        Media.onMove = { [weak self] player, place in
            guard let self = self, self.track?.app == player else { return }
            self.track?.place = place
            self.track?.seen = Date()
        }
        let center = DistributedNotificationCenter.default()
        for name in ["com.spotify.client.PlaybackStateChanged", "com.apple.Music.playerInfo"] {
            center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] note in
                self?.heard(note.userInfo ?? [:], spotify: name.contains("spotify"))
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if let id = app?.bundleIdentifier, id == self?.track?.app { self?.track = nil }
        }
    }

    private func heard(_ info: [AnyHashable: Any], spotify: Bool) {
        // With an app of your choice, another one that plays does not take over the card.
        if let only = choice.app, only != (spotify ? "com.spotify.client" : "com.apple.Music") { return }
        let state = info["Player State"] as? String ?? ""
        guard state != "Stopped", let title = info["Name"] as? String else {
            track = nil
            cover = nil
            return
        }
        let milliseconds = (info["Duration"] as? NSNumber ?? info["Total Time"] as? NSNumber)?.doubleValue ?? 0
        let place = (info["Playback Position"] as? NSNumber)?.doubleValue
        let same = track?.title == title && track?.artist == info["Artist"] as? String
        // Music does not say where it is in the song, so count on from what we know.
        let known = same ? track?.now() ?? 0 : 0
        track = Track(
            app: spotify ? "com.spotify.client" : "com.apple.Music", title: title,
            artist: info["Artist"] as? String ?? "", album: info["Album"] as? String ?? "",
            length: milliseconds / 1000, playing: state == "Playing", place: place ?? known, seen: Date())
        fetchCover()
    }

    /// The picture needs the Automation permission, so it has its own switch and is off at first.
    private func fetchCover() {
        guard Stage.shared.config.parts.gadgets.artwork, let track = track else {
            cover = nil
            return
        }
        let key = track.title + track.artist + track.album
        guard key != coverOf else { return }
        coverOf = key
        cover = nil
        let spotify = track.app == "com.spotify.client"
        let script = spotify
            ? "tell application id \"com.spotify.client\" to return artwork url of current track"
            : "tell application id \"com.apple.Music\" to return raw data of artwork 1 of current track"
        Media.line.async { [weak self] in
            var failed: NSDictionary?
            guard let answer = NSAppleScript(source: script)?.executeAndReturnError(&failed), failed == nil else { return }
            var picture: NSImage?
            if spotify {
                // Spotify only gives the address of the picture on its own server.
                if let text = answer.stringValue, let url = URL(string: text), url.scheme == "https",
                   url.host?.hasSuffix(".scdn.co") == true, let data = try? Data(contentsOf: url) { picture = NSImage(data: data) }
            } else {
                picture = NSImage(data: answer.data)
            }
            DispatchQueue.main.async { if self?.coverOf == key { self?.cover = picture } }
        }
    }

    func toggle() {
        Media.press(.toggle, choice)
    }

    func skip(_ seconds: Int) { Media.skip(Double(seconds), choice) }

    /// `part` is 0 at the start of the song and 1 at the end.
    func go(to part: Double) {
        guard let track = track, track.length > 0 else { return }
        Media.go(to: min(1, max(0, part)) * track.length, in: track.app)
    }

    func next() { Media.press(.next, choice) }
    func back() { Media.press(.back, choice) }

    func openPlayer() {
        let id = track?.app ?? choice.app ?? "com.spotify.client"
        let spare = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music")
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) ?? spare else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }
}
