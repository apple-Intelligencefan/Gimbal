import Foundation

/// Where the finger goes in the small moving picture beside a test.
enum PadMove { case none, left, right, bottom, row, rest, draw, two, circle, press }

struct TestStep: Identifiable, Equatable {
    /// `automatic` needs no hands, `doing` is noticed by Gimbal itself, `asking` is something only you can tell.
    enum Way { case automatic, doing, asking }

    let id: String
    let title: String
    let line: String
    let way: Way
    var move = PadMove.none
    var needs = 1
    /// The switches that this step proves. The build stops when a switch has no test.
    var covers: [String] = []
    /// The app it belongs to. Steps of an app you do not use are left out.
    var part = Part.trackpad
}

enum TestPlan {
    /// Everything there is to test, or only what belongs to the apps that are on.
    static func steps(_ config: Config, all: Bool = false) -> [TestStep] {
        let general: Set<String> = ["permission", "icon", "login", "update"]
        let list = trackpad(config) + running + apps
        return all ? list : list.filter { general.contains($0.id) || config.isOn($0.part) }
    }

    /// Every app that you can see has to answer that it runs.
    private static let running: [TestStep] = Part.allCases.filter { $0 != .trackpad }.map { part in
        TestStep(id: "runs-" + part.rawValue, title: part.title, line: "This app is running.", way: .automatic, covers: [part.rawValue + ".on"], part: part)
    }

    /// Only you can see if these are right, so Gimbal asks.
    private static let apps: [TestStep] = {
        func ask(_ part: Part, _ id: String, _ title: String, _ line: String, _ covers: [String]) -> TestStep {
            TestStep(id: part.rawValue + "-" + id, title: title, line: line, way: .asking, covers: covers.map { part.rawValue + "." + $0 }, part: part)
        }
        return [
            ask(.dock, "see", "The Dock", "Look at the bottom of your screen. Is Gimbal's Dock there, in glass pieces, and is Apple's own Dock gone?", ["pieces", "hideApple"]),
            ask(.dock, "point", "Point At The Dock", "Move the pointer over the Dock. Does every app show its name, and does it react the way you chose?", ["names"]),
            ask(.dock, "open", "Open Apps", "Open an app that is not in your Dock. Does it appear there, with a dot under it?", ["openApps", "openDots"]),
            ask(.dock, "ends", "Downloads And Trash", "Click Downloads and then the Trash in the Dock. Do both open?", ["downloads", "trash"]),
            ask(.dock, "scroll", "Scroll On The Dock", "Scroll with two fingers on the Timer in the Dock. Do the minutes change?", ["scrollGadgets"]),
            ask(.island, "open", "Open The Notch", "Rest the pointer on the pill at the top of the screen, or click it. Does it open?", ["hover"]),
            ask(.island, "live", "Live In The Notch", "Start a timer in it and move the pointer away. Does the pill count down?", ["live"]),
            ask(.island, "keys", "Volume And Brightness", "Press the volume and brightness keys. Do both levels show in the notch?", ["volumeSign", "lightSign"]),
            ask(.island, "caps", "Caps Lock", "Press Caps Lock twice. Does the notch say so both times?", ["capsSign"]),
            ask(.island, "power", "Charger And Internet", "Pull out the charger, or switch Wi-Fi off and on. Does the notch tell you?", ["powerSign", "netSign"]),
            ask(.island, "mic", "Microphone", "Start a voice memo for a moment. Do you see an orange dot in the notch?", ["micSign"]),
            ask(.widgets, "see", "Desktop Widgets", "Press F11 to see your desktop. Are your widgets there, also on another Space?", ["everySpace"]),
            ask(.widgets, "drag", "Move A Widget", "Drag a widget and let go. Does it line up with the others? Then lock them in the right click menu and try again.", ["snap", "locked"]),
            ask(.menuBar, "see", "Menu Bar", "Do you see Gimbal's figures at the top right, with small symbols? Click one. Does its card open?", ["symbols"]),
            ask(.windows, "keys", "Window Shortcuts", "Press ⌃⌥← and then again. Does this window glide to the left half, and then to two thirds?", ["keys", "glide", "cycle"]),
            ask(.windows, "drag", "Drag To An Edge", "Drag a window to the right edge until you see glass, and let go. Does it fill the right half?", ["drag", "preview"]),
            ask(.windows, "anywhere", "Move From Anywhere", "Hold ⌃⌥ and drag in the middle of a window. Does it move?", ["anywhere"]),
            ask(.windows, "grid", "Window Grid", "Press ⌃⌥Space and drag over the dots. Does the window take that place?", ["grid"]),
            ask(.windows, "strip", "Side Strip", "Press ⌃⌥B with two windows open. Do they stand next to each other?", ["strip"]),
            ask(.windows, "desks", "Desks", "Press ⌃⌥⇧1, move a few windows and press ⌃⌥1. Are they back in their places?", ["desks"]),
            ask(.clipboard, "open", "Clipboard", "Copy two different texts and a picture, then press ⇧⌘V. Are all three there? Press Return on one. Is it pasted?", ["pictures", "pasteAtOnce"]),
            ask(.clipboard, "tap", "Tap Left ⌘ Twice", "If you switched it on: tap the left ⌘ key twice. Does the clipboard open?", ["doubleTap"]),
            ask(.clipboard, "secret", "Private Copies", "Copy a password from a password manager, and a code of six digits. Is the password missing, and is the code gone after 10 minutes?", ["skipPasswords", "forgetCodes"]),
            ask(.wallpapers, "set", "Wallpapers", "Click a wallpaper in its tab. Does your desktop change, on every Space?", ["everySpace"]),
            ask(.wallpapers, "pairs", "Light And Dark", "Switch your Mac between light and dark. Does the wallpaper follow?", ["pairs"]),
            ask(.wallpapers, "stars", "Favorites", "Give two wallpapers a star and choose Every Hour. Does only one of those two come next?", ["onlyFavorites"]),
            ask(.files, "open", "Files", "Press ⌃⌥⌘F. Does the file browser open, with sizes behind the folders and a preview on the right?", ["sizes", "preview"]),
            ask(.files, "two", "Two Panes", "Press ⌘2 in Files. Do you see two folders, and can you drag a file from one to the other?", ["twoPanes"]),
            ask(.files, "hidden", "Hidden Files And Git", "Press ⇧⌘. in Files. Do hidden files appear? In a git project, do changed files have a letter?", ["hidden", "gitMarks"]),
            ask(.cargo, "open", "Cargo", "Press ⌃⌥⌘G, then open Gimbal Cargo from Applications. Does the same window open, with every file explained under All Files?", ["ownApp", "hidden"]),
            ask(.cargo, "glide", "Slow Select", "In All Files, hold ⌘ and press on a row. Does the choice glide down by itself, faster with ⌘+, and stop when you let go?", []),
            ask(.cargo, "claude", "Made By Claude", "Open Made By Claude. Do you see the apps and projects that Claude made, also those on your server?", ["server"]),
            ask(.colors, "scan", "Scan A Color", "Press ⌃⌥⌘C and do what the screen says. Does your screen light up, does the color flow over it, and is your brightness back afterwards?", ["fullLight", "sensor"]),
            ask(.colors, "copy", "The Code", "Paste somewhere right after a scan. Is it the code that was on the screen? Is it in your clipboard history too?", ["copyAtOnce"]),
            ask(.colors, "three", "Three Scans", "Switch on Three Scans and scan the same thing. Does it ask you to take it away in between?", ["threeTimes"]),
        ]
    }()

    private static func trackpad(_ config: Config) -> [TestStep] {
        let key = config.trigger.title
        let pad = config.forTesting().layout(for: nil)
        let shapes = pad.shapes.filter { $0.on }.count
        return [
            TestStep(id: "permission", title: "Accessibility", line: "Lets Gimbal hold the pointer and press keys.", way: .automatic),
            TestStep(id: "touch", title: "Trackpad", line: "Gimbal can read your trackpad.", way: .automatic),
            TestStep(id: "volume", title: "Volume", line: "The sound level can be read.", way: .automatic),
            TestStep(id: "light", title: "Brightness", line: "The screen level can be read.", way: .automatic),
            TestStep(id: "icon", title: "Menu Bar Icon", line: "Shown or hidden, the way you chose.", way: .automatic, covers: ["menuBarIcon"]),
            TestStep(id: "login", title: "Open At Login", line: "Your Mac has the same choice as Gimbal.", way: .automatic, covers: ["openAtLogin"]),
            TestStep(id: "battery", title: "Battery", line: "The battery level can be read.", way: .automatic, covers: ["restOnLowBattery"]),
            TestStep(id: "update", title: "Auto Update", line: "Gimbal knows where new versions come from.", way: .automatic, covers: ["autoUpdate", "updateNotes"]),

            TestStep(id: "key", title: "Open The Pad", line: "Press and hold \(key). You use it in almost every step.", way: .doing),
            TestStep(id: "right", title: "Right Edge", line: "Hold \(key) and slide one finger along the right edge.", way: .doing, move: .right, covers: ["rightSlider"]),
            TestStep(id: "left", title: "Left Edge", line: "Now the same along the left edge.", way: .doing, move: .left, covers: ["leftSlider"]),
            TestStep(id: "bottom", title: "Bottom Edge", line: "Slide from left to right along the bottom edge.", way: .doing, move: .bottom, covers: ["bottomSlider"]),
            TestStep(id: "buttons", title: "Buttons", line: "Slide across the top row and lift your finger to press. Press two different buttons.",
                     way: .doing, move: .row, needs: min(2, max(1, pad.buttons.count)), covers: ["buttons"]),
            TestStep(id: "rest", title: "Second Action", line: "Rest your finger on \(restName(pad)) in the top row until the action changes.",
                     way: .doing, move: .rest, covers: ["holdButtons"]),
            TestStep(id: "skip", title: "Skip In A Song", line: "Play a song in Spotify or Music. Hold \(key) and slide along the bottom edge. Does the song jump 5 seconds with each tick? macOS asks once if Gimbal may control the player: click OK.",
                     way: .asking, move: .bottom),
            TestStep(id: "shapes", title: "Shapes", line: "Draw different shapes from below in the middle of the pad.",
                     way: .doing, move: .draw, needs: min(3, max(1, shapes)), covers: ["shapes", "closest"]),
            TestStep(id: "two", title: "Two Finger Tap", line: "Hold \(key) and tap once with two fingers.", way: .doing, move: .two, covers: ["twoFingerTap"]),
            TestStep(id: "pointer", title: "Hold The Pointer", line: "Hold \(key), move your finger in big circles, lift it, then let go of the key. The pointer has to stay put.",
                     way: .doing, move: .circle, covers: ["freezePointer"]),
            TestStep(id: "click", title: "Click In The Middle", line: "Put the pointer on Click Here first. Then hold \(key) and press the middle of the trackpad.",
                     way: .doing, move: .press, covers: ["middleClicks", "plainClicks"]),
            TestStep(id: "type", title: "Typing Closes The Pad", line: "Hold \(key) and press the letter A.", way: .doing, covers: ["typingCloses"]),
            TestStep(id: "latch", title: "Stay Open", line: "Tap \(key) twice, quickly. Press Esc to close the pad again.", way: .doing, covers: ["latch"]),
            TestStep(id: "apps", title: "Layouts For Apps", line: "Click the Finder in your Dock, then come back to this window.", way: .doing, covers: ["appLayouts"]),
            TestStep(id: "see", title: "The Display", line: "Hold \(key) and draw a shape. Does your line turn into a clean drawing, and does it wait until you let go of the key?",
                     way: .asking, move: .draw, covers: ["display", "trail", "results", "animations", "onRelease", "opening"]),
            TestStep(id: "feel", title: "Ticks In The Trackpad", line: "Hold \(key) and slide along the right edge. Do you feel small taps?",
                     way: .asking, move: .right, covers: ["haptics"]),
            TestStep(id: "hear", title: "Sounds", line: "Turn your volume up a little and press a button in the top row. Do you hear a soft sound?",
                     way: .asking, move: .row, covers: ["sounds"]),
        ]
    }

    private static func restName(_ pad: PadLayout) -> String {
        guard let button = pad.buttons.first(where: { !$0.hold.isEmpty }) else { return "a button" }
        return button.tap.title
    }
}

extension Config {
    /// What Test Mode uses: your own key, look, feel and shapes, with every part of the pad switched on.
    /// It only lives in memory. Your real settings are never changed by a test.
    func forTesting() -> Config {
        var test = self
        test.enabled = true
        test.quietApps = []
        test.switches = Switches()
        test.switches.twoFingerTap = true
        test.switches.plainClicks = true
        test.switches.latch = true
        test.switches.sounds = true

        let normal = PadLayout.everywhere
        let at = test.layouts.firstIndex { $0.id == PadLayout.everywhereID }
        var pad = at.map { test.layouts[$0] } ?? normal
        if pad.left.kind == .off { pad.left = normal.left }
        if pad.right.kind == .off { pad.right = normal.right }
        if pad.bottom.kind == .off { pad.bottom = SliderSlot(.seek) }
        if pad.buttons.count < 2 { pad.buttons = normal.buttons }
        if !pad.buttons.contains(where: { !$0.hold.isEmpty }) { pad.buttons[0].hold = PadAction(.mute) }
        if !pad.shapes.contains(where: { $0.on }) { pad.shapes = normal.shapes }
        if pad.twoFingerTap.isEmpty { pad.twoFingerTap = PadAction(.missionControl) }
        if let at = at { test.layouts[at] = pad } else { test.layouts.insert(pad, at: 0) }

        let finder = "com.apple.finder"
        if !test.layouts.contains(where: { $0.on && $0.apps.contains(finder) }) {
            var own = PadLayout()
            own.name = "Finder"
            own.apps = [finder]
            test.layouts.append(own)
        }
        return test
    }
}
