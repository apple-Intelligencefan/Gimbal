import AppKit
import CoreImage
import CoreServices
import SwiftUI
import UniformTypeIdentifiers

/// Works out a sum without ever running text as code.
struct Sum {
    private let text: [Character]
    private var at = 0

    static func of(_ text: String) -> Double? {
        var clean = text.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: ",", with: ".")
        clean.removeAll { $0 == " " }
        guard !clean.isEmpty, clean.count < 200 else { return nil }
        var sum = Sum(text: Array(clean))
        guard let value = sum.plus(0), sum.at == sum.text.count, value.isFinite else { return nil }
        return value
    }

    private init(text: [Character]) { self.text = text }

    private var next: Character? { at < text.count ? text[at] : nil }

    private mutating func take(_ c: Character) -> Bool {
        guard next == c else { return false }
        at += 1
        return true
    }

    private mutating func plus(_ deep: Int) -> Double? {
        guard deep < 40, var left = times(deep) else { return nil }
        while true {
            if take("+") {
                guard let right = times(deep) else { return nil }
                left += right
            } else if take("-") {
                guard let right = times(deep) else { return nil }
                left -= right
            } else { return left }
        }
    }

    private mutating func times(_ deep: Int) -> Double? {
        guard var left = power(deep) else { return nil }
        while true {
            if take("*") {
                guard let right = power(deep) else { return nil }
                left *= right
            } else if take("/") {
                guard let right = power(deep), right != 0 else { return nil }
                left /= right
            } else { return left }
        }
    }

    private mutating func power(_ deep: Int) -> Double? {
        guard deep < 40 else { return nil }
        if take("-") { return power(deep + 1).map { -$0 } }
        guard var base = one(deep) else { return nil }
        while take("%") { base /= 100 }
        if take("^") {
            guard let up = power(deep + 1) else { return nil }
            return pow(base, up)
        }
        return base
    }

    private mutating func one(_ deep: Int) -> Double? {
        if take("(") {
            guard let inside = plus(deep + 1), take(")") else { return nil }
            return inside
        }
        var digits = ""
        while let c = next, c.isASCII, c.isNumber || c == "." {
            digits.append(c)
            at += 1
        }
        return Double(digits)
    }

    static func write(_ value: Double) -> String {
        if value == value.rounded() && abs(value) < 1e15 { return String(Int(value)) }
        return String(format: "%.8g", value)
    }
}

struct CalculatorCard: View {
    @ObservedObject private var theme = Theme.shared
    @State private var text = ""
    let size: GadgetSize
    private let keys = ["7", "8", "9", "/", "4", "5", "6", "*", "1", "2", "3", "-", "0", ".", "%", "+"]

    private var answer: String { Sum.of(text).map { Sum.write($0) } ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            CardHead(gadget: .calculator)
            TextField("12 × 4.5", text: $text).textFieldStyle(.plain).font(.system(size: 16, weight: .semibold).monospacedDigit()).foregroundColor(Ink.sand)
                .onSubmit { if !answer.isEmpty { text = answer } }
            HStack {
                Text(answer.isEmpty ? "=" : "= " + answer).font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(theme.hot).lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 4)
                Button { Copy.text(answer) } label: { Image(systemName: "doc.on.doc") }.buttonStyle(DropButton(size: 26))
                    .disabled(answer.isEmpty).accessibilityLabel("Copy the answer")
            }
            if size == .large {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(keys, id: \.self) { key in
                        Button { text += key } label: { Text(key).frame(maxWidth: .infinity) }.buttonStyle(DropButton(size: 38))
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

enum Copy {
    static func text(_ text: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        Hub.shared.sign?("doc.on.doc", "Copied", String(text.prefix(40)))
    }
}

struct ColorsCard: View {
    @ObservedObject private var hub = Hub.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CardHead(gadget: .colors)
            Button("Pick A Color") { hub.pickColor() }.buttonStyle(PillButton(on: true))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 22), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(hub.data.colors, id: \.self) { hex in
                    Button { Copy.text("#" + hex) } label: {
                        Circle().fill(Color(nsColor: NSColor(hex: hex))).frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain).help("Copy #\(hex)").accessibilityLabel("Copy color \(hex)")
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct ShelfCard: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var theme = Theme.shared
    @State private var over = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHead(gadget: .shelf, end: hub.data.shelf.isEmpty ? "" : "\(hub.data.shelf.count)")
            if hub.shelf.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 22)).foregroundColor(over ? theme.hot : Ink.muted)
                    Text("Drop files here").quiet(11.5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 6)], spacing: 8) {
                        ForEach(hub.shelf, id: \.self) { url in item(url) }
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onDrop(of: [.fileURL], isTargeted: $over) { Drops.files($0) { hub.shelve($0) } }
    }

    private func item(_ url: URL) -> some View {
        VStack(spacing: 2) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 36, height: 36)
            Text(url.lastPathComponent).quiet(9).lineLimit(1).truncationMode(.middle)
        }
        .onDrag { NSItemProvider(object: url as NSURL) }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(url) }
            Button("Show In Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Button("Take Off The Shelf") { hub.data.shelf.removeAll { $0 == url.path } }
            Button("Empty The Shelf") { hub.data.shelf = [] }
        }
        .help(url.path)
    }
}

enum Drops {
    /// Collects the files of one drop and hands them over together.
    static func files(_ providers: [NSItemProvider], done: @escaping ([URL]) -> Void) -> Bool {
        let group = DispatchGroup()
        let lock = NSLock()
        var found: [URL] = []
        let fit = providers.filter { $0.canLoadObject(ofClass: URL.self) }
        for provider in fit {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url, url.isFileURL {
                    lock.lock()
                    found.append(url)
                    lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { if !found.isEmpty { done(found) } }
        return !fit.isEmpty
    }
}

struct ClipsCard: View {
    @ObservedObject private var store = ClipStore.shared
    let size: GadgetSize

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            CardHead(gadget: .clips, end: "\(store.items.count)")
            if !store.running {
                Text("Add Clipboard in the Gimbal launcher first.").quiet(11.5)
            } else if store.items.isEmpty {
                Text("What you copy shows up here.").quiet(11.5)
            }
            ForEach(store.items.prefix(size == .large ? 9 : 4)) { item in
                Button { store.copy(item) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: item.kind.symbol).font(.system(size: 10)).foregroundColor(Theme.shared.hot).frame(width: 13)
                        Text(item.secret ? "••••••••" : item.title).loud(11.5).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

struct QRCard: View {
    @State private var text = ""

    private static func code(_ text: String) -> NSImage? {
        guard !text.isEmpty, let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let small = filter.outputImage else { return nil }
        let big = small.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let image = CIContext().createCGImage(big, from: big.extent) else { return nil }
        return NSImage(cgImage: image, size: big.extent.size)
    }

    var body: some View {
        VStack(spacing: 6) {
            if let image = QRCard.code(text) {
                Image(nsImage: image).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
                    .padding(6).background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                    .accessibilityLabel("QR code")
            } else {
                Text("Copy a link and click Use Clipboard.").quiet(11.5).multilineTextAlignment(.center).frame(maxHeight: .infinity)
            }
            Button("Use Clipboard") { text = String((NSPasteboard.general.string(forType: .string) ?? "").prefix(900)) }.buttonStyle(PillButton(on: text.isEmpty))
        }
        .frame(maxWidth: .infinity)
    }
}

struct ConverterCard: View {
    private struct Pair {
        let a: String, b: String
        let there: (Double) -> Double
        let back: (Double) -> Double
        init(_ a: String, _ b: String, _ factor: Double) {
            self.a = a
            self.b = b
            there = { $0 * factor }
            back = { $0 / factor }
        }
        init(_ a: String, _ b: String, there: @escaping (Double) -> Double, back: @escaping (Double) -> Double) {
            self.a = a
            self.b = b
            self.there = there
            self.back = back
        }
    }

    private static let pairs = [
        Pair("Kilometers", "Miles", 0.6213712), Pair("Centimeters", "Inches", 0.3937008), Pair("Meters", "Feet", 3.28084),
        Pair("Kilograms", "Pounds", 2.204623), Pair("Kilonewtons", "Tons Of Thrust", 0.1019716),
        Pair("Celsius", "Fahrenheit", there: { $0 * 9 / 5 + 32 }, back: { ($0 - 32) * 5 / 9 }),
        Pair("Liters", "US Gallons", 0.2641721), Pair("Km/h", "Meters/s", 1 / 3.6), Pair("Bar", "PSI", 14.50377),
    ]

    @State private var pick = 0
    @State private var text = "1"
    @State private var turned = false

    var body: some View {
        let pair = ConverterCard.pairs[pick]
        let value = Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
        let answer = turned ? pair.back(value) : pair.there(value)
        VStack(alignment: .leading, spacing: 7) {
            Picker("Units", selection: $pick) {
                ForEach(0..<ConverterCard.pairs.count, id: \.self) { i in Text(ConverterCard.pairs[i].a + " · " + ConverterCard.pairs[i].b).tag(i) }
            }
            .labelsHidden().controlSize(.small)
            TextField("1", text: $text).textFieldStyle(.plain).font(.system(size: 18, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand)
            Text(turned ? pair.b : pair.a).quiet(11)
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Sum.write((answer * 10000).rounded() / 10000)).font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(Theme.shared.hot).lineLimit(1).minimumScaleFactor(0.5)
                    Text(turned ? pair.a : pair.b).quiet(11)
                }
                Spacer(minLength: 4)
                Button { turned.toggle() } label: { Image(systemName: "arrow.up.arrow.down") }.buttonStyle(DropButton(size: 28)).accessibilityLabel("Turn around")
            }
            Spacer(minLength: 0)
        }
    }
}

struct GeneratorCard: View {
    @State private var result = "Roll"

    var body: some View {
        VStack(spacing: 9) {
            Text(result).font(.system(size: result.count > 10 ? 14 : 30, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(Ink.sand).lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center).textSelection(.enabled)
                .frame(maxHeight: .infinity)
            HStack(spacing: 6) {
                Button { result = "\(Int.random(in: 1...6))" } label: { Image(systemName: "dice.fill") }.buttonStyle(DropButton(size: 28)).help("Dice")
                    .accessibilityLabel("Roll a dice")
                Button { result = Bool.random() ? "Heads" : "Tails" } label: { Image(systemName: "circle.circle.fill") }.buttonStyle(DropButton(size: 28)).help("Coin")
                    .accessibilityLabel("Flip a coin")
                Button { result = GeneratorCard.password() } label: { Image(systemName: "key.fill") }.buttonStyle(DropButton(size: 28)).help("Password")
                    .accessibilityLabel("Make a password")
                Button { Copy.secret(result) } label: { Image(systemName: "doc.on.doc") }.buttonStyle(DropButton(size: 28, on: true)).help("Copy")
                    .accessibilityLabel("Copy")
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Swift's own random numbers come from the system and are safe for passwords.
    static func password() -> String {
        let letters = Array("abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return (0..<4).map { _ in String((0..<5).map { _ in letters.randomElement()! }) }.joined(separator: "-")
    }
}

extension Copy {
    /// Marked as private, so clipboard histories leave it alone, Gimbal's own included.
    static func secret(_ text: String) {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([item])
        Hub.shared.sign?("doc.on.doc", "Copied", "Not kept in the history")
    }
}

struct DictionaryCard: View {
    @State private var word = ""

    private var meaning: String {
        let clean = word.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return "" }
        let range = DCSGetTermRangeInString(nil, clean as CFString, 0)
        guard range.location != kCFNotFound else { return "No such word." }
        return DCSCopyTextDefinition(nil, clean as CFString, range)?.takeRetainedValue() as String? ?? "No such word."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHead(gadget: .dictionary)
            TextField("Word", text: $word).textFieldStyle(.plain).font(.system(size: 16, weight: .bold)).foregroundColor(Ink.sand)
            ScrollView(showsIndicators: false) {
                Text(meaning).font(.system(size: 11.5)).foregroundColor(Ink.sand).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Developer

/// A card with a short list, for most of the developer widgets.
struct ListCard: View {
    let gadget: Gadget
    let rows: [(String, String)]
    let empty: String
    var press: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHead(gadget: gadget, end: rows.isEmpty ? "" : "\(rows.count)")
            if rows.isEmpty { Text(empty).quiet(11.5) }
            ForEach(Array(rows.prefix(5).enumerated()), id: \.offset) { i, row in
                Button { press?(i) } label: {
                    HStack {
                        Text(row.0).loud(12).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(row.1).quiet(11).lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(press == nil)
            }
            Spacer(minLength: 0)
        }
        .modifier(Looks(gadget: gadget))
    }
}

struct DeveloperCard: View {
    @ObservedObject private var probe = Probe.shared
    @ObservedObject private var live = Live.shared
    let gadget: Gadget

    var body: some View {
        switch gadget {
        case .servers:
            ListCard(gadget: gadget, rows: probe.servers.map { (":\($0.port)", $0.name) }, empty: "Nothing is listening.") { i in
                if let url = URL(string: "http://localhost:\(probe.servers[i].port)") { NSWorkspace.shared.open(url) }
            }
        case .git:
            ListCard(gadget: gadget, rows: probe.repos.map { ("\($0.name) · \($0.branch)", $0.changes == 0 ? "Clean" : "\($0.changes) Changed") },
                     empty: "Add a project in the settings.") { i in
                NSWorkspace.shared.open(URL(fileURLWithPath: probe.repos[i].path))
            }
        case .containers:
            ListCard(gadget: gadget, rows: probe.containers.map { ($0, "Running") }, empty: "No containers are running.")
        case .ping:
            VStack(alignment: .leading, spacing: 6) {
                CardHead(gadget: .ping, end: live.choices.pingHost)
                Text(probe.ping.map { "\(Int($0.rounded())) ms" } ?? "No Answer").font(.system(size: 24, weight: .bold, design: .rounded)).foregroundColor(Ink.sand)
                DotGraph(values: probe.pingPast, top: max(40, probe.pingPast.max() ?? 0))
            }
            .modifier(Looks(gadget: .ping))
        default:
            TimelineView(.periodic(from: .now, by: 1)) { time in
                let now = Int(time.date.timeIntervalSince1970)
                VStack(alignment: .leading, spacing: 7) {
                    CardHead(gadget: .stamp)
                    Button { Copy.text("\(now)") } label: {
                        Text(verbatim: "\(now)").font(.system(size: 18, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand)
                    }
                    .buttonStyle(.plain).help("Copy")
                    Button { Copy.text(ISO8601DateFormatter().string(from: time.date)) } label: {
                        Text(ISO8601DateFormatter().string(from: time.date)).quiet(11)
                    }
                    .buttonStyle(.plain).help("Copy")
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

// MARK: - All of them

/// The inside of one widget. The place that shows it brings the glass.
struct GadgetCard: View {
    let gadget: Gadget
    let size: GadgetSize

    var body: some View {
        inside.padding(full ? 0 : 14)
    }

    /// Pictures go all the way to the edge.
    private var full: Bool { gadget == .photos || gadget == .mirror }

    @ViewBuilder private var inside: some View {
        switch gadget {
        case .clock, .digital, .flip, .words, .worldClock, .calendar, .upNext, .countdown, .progress, .yearDots, .moon, .daylight, .weekend:
            timeCard
        case .timer, .pomodoro, .stopwatch, .todo, .note, .counter, .breathe, .music, .photos, .mirror:
            focusCard
        case .battery, .devices, .sound, .keepAwake, .activity, .network, .storage, .health, .wifi, .heat, .lock, .appearance, .launcher:
            macCard
        case .calculator: CalculatorCard(size: size)
        case .colors: ColorsCard()
        case .shelf: ShelfCard()
        case .clips: ClipsCard(size: size)
        case .qr: QRCard()
        case .converter: ConverterCard()
        case .generator: GeneratorCard()
        case .dictionary: DictionaryCard()
        case .claude: AICard(size: size)
        case .servers, .git, .containers, .ping, .stamp: DeveloperCard(gadget: gadget)
        }
    }

    @ViewBuilder private var timeCard: some View {
        switch gadget {
        case .clock: ClockCard()
        case .digital: DigitalCard(size: size)
        case .flip: FlipCard(size: size)
        case .words: WordsCard()
        case .worldClock: WorldCard()
        case .calendar: MonthCard(size: size)
        case .upNext: UpNextCard(size: size)
        case .countdown: CountdownCard(size: size)
        case .progress: ProgressCard()
        case .yearDots: YearCard()
        case .moon: MoonCard(size: size)
        case .daylight: DaylightCard()
        default: WeekendCard()
        }
    }

    @ViewBuilder private var focusCard: some View {
        switch gadget {
        case .timer: TimerCard(size: size)
        case .pomodoro: FocusCard()
        case .stopwatch: WatchCard()
        case .todo: TodoCard(size: size)
        case .note: NoteCard()
        case .counter: CounterCard()
        case .breathe: BreatheCard()
        case .music: MusicCard(size: size)
        case .photos: PhotoCard()
        default: MirrorCard()
        }
    }

    @ViewBuilder private var macCard: some View {
        switch gadget {
        case .battery: BatteryCard(size: size)
        case .devices: DevicesCard()
        case .sound: SoundCard()
        case .keepAwake: AwakeCard()
        case .activity: ActivityCard(size: size)
        case .network: NetworkCard()
        case .storage: StorageCard()
        case .health: HealthCard()
        case .wifi: WifiCard()
        case .heat: HeatCard()
        case .lock: LockCard()
        case .appearance: LookCard()
        default: LauncherCard()
        }
    }
}

extension Gadget {
    /// The size a card opens in from the Dock, the notch and the menu bar.
    var cardSize: GadgetSize {
        switch self {
        case .calculator, .shelf, .clips, .dictionary, .calendar, .todo, .mirror, .claude: return .large
        case .clock, .words, .counter, .breathe, .pomodoro, .stopwatch, .lock, .appearance, .generator, .qr, .converter, .keepAwake, .sound,
             .storage, .health, .wifi, .weekend, .progress, .worldClock, .countdown, .devices, .network, .stamp: return .small
        default: return .medium
        }
    }
}
