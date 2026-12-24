import Foundation

/// Ready made pads. Written compactly: "cmd+t|New Tab" is a shortcut with its name.
struct PadTemplate: Identifiable {
    enum Kind: String, CaseIterable { case everyday = "Everyday", apps = "For One App" }

    let name: String
    let symbol: String
    let about: String
    let kind: Kind
    let apps: [String]
    let left: SliderKind
    let right: SliderKind
    let bottom: SliderKind
    let buttons: [PadAction]

    var id: String { name }

    func layout() -> PadLayout {
        var out = PadLayout()
        out.name = name
        out.apps = apps
        out.left = SliderSlot(left)
        out.right = SliderSlot(right)
        out.bottom = SliderSlot(bottom)
        out.buttons = buttons.map { PadButton($0) }
        return out
    }

    private static func k(_ text: String) -> PadAction {
        let parts = text.split(separator: "|", maxSplits: 1).map(String.init)
        return PadAction(.keystroke, parts[0], parts.count > 1 ? parts[1] : "")
    }

    private static func a(_ kind: ActionKind) -> PadAction { PadAction(kind) }

    private static func day(
        _ name: String, _ symbol: String, _ about: String, _ left: SliderKind, _ right: SliderKind,
        _ bottom: SliderKind, _ buttons: [PadAction]
    ) -> PadTemplate {
        PadTemplate(name: name, symbol: symbol, about: about, kind: .everyday, apps: [],
                    left: left, right: right, bottom: bottom, buttons: buttons)
    }

    private static func app(
        _ name: String, _ apps: [String], _ symbol: String, _ about: String, _ left: SliderKind,
        _ right: SliderKind, _ bottom: SliderKind, _ buttons: [PadAction]
    ) -> PadTemplate {
        PadTemplate(name: name, symbol: symbol, about: about, kind: .apps, apps: apps,
                    left: left, right: right, bottom: bottom, buttons: buttons)
    }

    static let all: [PadTemplate] = everyday + work + create + play

    private static let everyday: [PadTemplate] = [
        day("Launch Pad", "flame", "Music on top, light and sound at the sides.",
            .brightness, .volume, .off, [a(.previousTrack), a(.playPause), a(.nextTrack)]),
        day("Mission Deck", "rectangle.3.group", "Fly between windows, apps and desktops.",
            .apps, .volume, .desktops, [a(.missionControl), a(.appWindows), a(.showDesktop), a(.spotlight)]),
        day("Window Docking", "rectangle.split.2x1", "Snap windows without the mouse.",
            .apps, .volume, .desktops, [a(.snapLeft), a(.snapFill), a(.snapCenter), a(.snapRight)]),
        day("Homework", "book", "Copy, paste and take back mistakes.",
            .undo, .scroll, .tabs, [a(.copy), a(.paste), a(.undo), a(.find), a(.lastApp)]),
        day("Web Cruiser", "globe", "Tabs along the bottom, the page on the right.",
            .zoom, .scroll, .tabs, [a(.back), a(.forward), a(.reload), a(.newTab), a(.closeTab)]),
        day("Film Night", "film", "Skip along the bottom, play with one tap.",
            .brightness, .volume, .seek, [k("space|Play"), k("f|Full Screen"), a(.mute)]),
        day("Snapshot", "camera.viewfinder", "Every kind of screenshot.",
            .zoom, .volume, .off, [a(.shotArea), a(.shotScreen), a(.shotTools), k("ctrl+shift+cmd+4|To Clipboard")]),
        day("Presenter", "play.rectangle", "Slides, pointer free.",
            .brightness, .volume, .off, [k("left|Back"), k("right|Next Slide"), k("b|Black"), k("escape|Stop")]),
        day("Reader", "eyeglasses", "Long pages, calm light.",
            .brightness, .scroll, .zoom, [k("pageup|Page Up"), k("pagedown|Page Down"), a(.find)]),
        day("Night Shift", "moon.stars", "Dim everything, then sleep.",
            .brightness, .volume, .keyboardLight, [a(.playPause), a(.mute), a(.sleepDisplay), a(.lockScreen)]),
        day("Bare Minimum", "circle.grid.2x1", "Two sliders and nothing else.",
            .brightness, .volume, .off, []),
    ]

    private static let work: [PadTemplate] = [
        app("Safari", ["com.apple.Safari"], "safari", "Tabs, tab overview and reading mode.",
            .zoom, .scroll, .tabs, [a(.back), a(.newTab), k("shift+cmd+\\|All Tabs"), k("shift+cmd+r|Reader"), a(.reopenTab)]),
        app("Chrome", ["com.google.Chrome"], "globe", "Tabs, search in tabs and downloads.",
            .zoom, .scroll, .tabs, [a(.back), a(.newTab), k("shift+cmd+a|Find Tab"), k("shift+cmd+j|Downloads"), a(.reopenTab)]),
        app("Claude", ["com.anthropic.claudefordesktop"], "sparkles", "New chat, paste and scroll back.",
            .zoom, .scroll, .undo, [k("cmd+n|New Chat"), a(.paste), a(.copy), k("return|Send")]),
        app("ChatGPT", ["com.openai.chat", "com.openai.codex"], "bubble.left.and.text.bubble.right", "New chat, paste and send.",
            .zoom, .scroll, .undo, [k("cmd+n|New Chat"), a(.paste), a(.copy), k("return|Send")]),
        app("VS Code", ["com.microsoft.VSCode"], "chevron.left.forwardslash.chevron.right", "Commands, terminal and quick jumps.",
            .undo, .scroll, .tabs, [k("shift+cmd+p|Commands"), k("cmd+p|Go To File"), k("ctrl+`|Terminal"), k("cmd+/|Comment"), a(.save)]),
        app("IDLE", ["org.python.IDLE"], "terminal", "Run your Python with one tap.",
            .undo, .scroll, .zoom, [k("f5|Run"), a(.save), k("cmd+]|Indent"), k("cmd+[|Unindent")]),
        app("Android Studio", ["com.google.android.studio"], "hammer", "Run, build and find anything.",
            .undo, .scroll, .tabs, [k("ctrl+r|Run"), k("cmd+f9|Build"), k("shift+cmd+a|Find Action"), k("alt+cmd+l|Tidy Code")]),
        app("Xcode", ["com.apple.dt.Xcode"], "hammer.fill", "Build, run, stop and test.",
            .undo, .scroll, .tabs, [k("cmd+b|Build"), k("cmd+r|Run"), k("cmd+.|Stop"), k("cmd+u|Test"), k("shift+cmd+o|Open Quickly")]),
        app("Terminal", ["com.apple.Terminal"], "terminal.fill", "Old commands, clear and stop.",
            .zoom, .scroll, .tabs, [k("up|Last Command"), k("ctrl+c|Stop"), k("cmd+k|Clear"), a(.newTab)]),
        app("Finder", ["com.apple.finder"], "folder", "Views, info and new folders.",
            .undo, .scroll, .tabs, [a(.back), k("cmd+up|Folder Up"), k("space|Quick Look"), k("shift+cmd+n|New Folder"), k("cmd+i|Info")]),
        app("Mail", ["com.apple.mail"], "envelope", "Read, answer and tidy up.",
            .undo, .scroll, .off, [k("cmd+r|Reply"), k("cmd+n|New Mail"), k("shift+cmd+n|Get Mail"), k("ctrl+cmd+a|Archive")]),
        app("Outlook", ["com.microsoft.Outlook"], "envelope.fill", "Read, answer and tidy up.",
            .undo, .scroll, .off, [k("cmd+r|Reply"), k("cmd+n|New Mail"), k("cmd+1|Mail"), k("cmd+2|Calendar")]),
        app("Notes", ["com.apple.Notes"], "note.text", "New notes, checklists and headings.",
            .undo, .scroll, .zoom, [k("cmd+n|New Note"), k("shift+cmd+l|Checklist"), k("shift+cmd+h|Heading"), k("cmd+b|Bold")]),
        app("Pages", ["com.apple.iWork.Pages"], "doc.richtext", "Style text while you write.",
            .undo, .scroll, .zoom, [k("cmd+b|Bold"), k("cmd+i|Italic"), k("cmd+u|Underline"), a(.save)]),
        app("Keynote", ["com.apple.iWork.Keynote"], "play.rectangle.fill", "Build slides, then play them.",
            .undo, .scroll, .zoom, [k("alt+cmd+p|Play"), k("shift+cmd+n|New Slide"), k("cmd+d|Duplicate"), k("alt+shift+cmd+g|Ungroup")]),
        app("Numbers", ["com.apple.iWork.Numbers"], "tablecells", "Rows and quick edits.",
            .undo, .scroll, .zoom, [a(.copy), a(.paste), k("alt+down|Add Row"), k("alt+right|Add Column")]),
        app("PowerPoint", ["com.microsoft.Powerpoint"], "rectangle.on.rectangle", "Build slides, then play them.",
            .undo, .scroll, .zoom, [k("cmd+return|Play"), k("shift+cmd+n|New Slide"), k("cmd+d|Duplicate"), a(.save)]),
        app("Word", ["com.microsoft.Word"], "doc.text", "Style text while you write.",
            .undo, .scroll, .zoom, [k("cmd+b|Bold"), k("cmd+i|Italic"), a(.find), a(.save)]),
    ]

    private static let create: [PadTemplate] = [
        app("Bambu Studio", ["com.bambulab.bambu-studio"], "printer", "Slice, arrange and look around.",
            .zoom, .scroll, .undo, [k("cmd+r|Slice"), k("a|Arrange"), k("f|Lay Flat"), k("cmd+i|Import"), a(.save)]),
        app("Photos", ["com.apple.Photos"], "photo", "Edit, favorite and compare.",
            .zoom, .volume, .off, [k("return|Edit"), k(".|Favorite"), k("m|Original"), k("cmd+r|Rotate")]),
        app("Preview", ["com.apple.Preview"], "doc.viewfinder", "Zoom, rotate and mark up.",
            .zoom, .scroll, .off, [k("cmd+0|Real Size"), k("cmd+9|Fit"), k("cmd+r|Rotate"), k("shift+cmd+a|Mark Up")]),
        app("Figma", ["com.figma.Desktop"], "pencil.and.outline", "Tools and frames.",
            .zoom, .undo, .tabs, [k("v|Move"), k("f|Frame"), k("t|Text"), k("cmd+g|Group"), k("shift+1|Zoom To Fit")]),
        app("Photoshop", ["com.adobe.Photoshop"], "paintbrush", "Brush, erase and transform.",
            .zoom, .undo, .off, [k("b|Brush"), k("e|Eraser"), k("cmd+t|Transform"), k("cmd+j|Copy Layer"), k("cmd+d|Deselect")]),
        app("Final Cut Pro", ["com.apple.FinalCut"], "film.stack", "Play, blade and join.",
            .zoom, .volume, .seek, [k("j|Rewind"), k("space|Play"), k("l|Fast"), k("cmd+b|Blade"), k("shift+z|Fit")]),
        app("Logic Pro", ["com.apple.logic10"], "pianokeys", "Record, loop and mix.",
            .zoom, .volume, .undo, [k("return|To Start"), k("space|Play"), k("r|Record"), k("c|Loop"), k("x|Mixer")]),
        app("OBS", ["com.obsproject.obs-studio"], "record.circle", "Sound and light while you stream.",
            .brightness, .volume, .off, [a(.mute), a(.showDesktop), a(.lastApp)]),
    ]

    private static let play: [PadTemplate] = [
        app("Spotify", ["com.spotify.client"], "music.note", "Music with search and shuffle.",
            .brightness, .volume, .seek, [a(.previousTrack), k("space|Play"), a(.nextTrack), k("cmd+k|Search"), k("cmd+s|Shuffle")]),
        app("Music", ["com.apple.Music"], "music.note.list", "Music with lyrics and queue.",
            .brightness, .volume, .off, [a(.previousTrack), a(.playPause), a(.nextTrack), k("alt+cmd+u|Up Next")]),
        app("VLC", ["org.videolan.vlc"], "play.tv", "Play, skip and fill the screen.",
            .brightness, .volume, .seek, [k("space|Play"), k("cmd+f|Full Screen"), k("s|Subtitles"), a(.mute)]),
        app("Discord", ["com.hnc.Discord"], "headphones", "Mute, deafen and jump around.",
            .brightness, .volume, .off, [k("shift+cmd+m|Mute Mic"), k("shift+cmd+d|Deafen"), k("cmd+k|Jump To")]),
        app("WhatsApp", ["net.whatsapp.WhatsApp"], "message", "Chats and emoji.",
            .brightness, .scroll, .off, [k("cmd+n|New Chat"), a(.find), a(.emoji), a(.paste)]),
        app("Messages", ["com.apple.MobileSMS"], "message.fill", "Chats and emoji.",
            .brightness, .scroll, .off, [k("cmd+n|New Message"), a(.find), a(.emoji), a(.paste)]),
    ]
}
