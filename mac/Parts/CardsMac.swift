import AVFoundation
import AppKit
import SwiftUI

struct MusicCard: View {
    @ObservedObject private var music = Music.shared
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var live = Live.shared
    let size: GadgetSize

    var body: some View {
        if size == .small {
            VStack(spacing: 7) {
                cover.frame(width: 62, height: 62)
                words.multilineTextAlignment(.center)
                buttons(21, gap: 5)
            }
            .frame(maxHeight: .infinity)
        } else {
            HStack(spacing: 14) {
                cover.aspectRatio(1, contentMode: .fit)
                VStack(alignment: .leading, spacing: 7) {
                    Spacer(minLength: 0)
                    words
                    place
                    buttons(30)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var cover: some View {
        Button { music.openPlayer() } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient(
                    colors: [theme.hot, theme.warm.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
                if let picture = music.cover {
                    Image(nsImage: picture).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "music.note").font(.system(size: 26, weight: .bold)).foregroundColor(Ink.sand)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: theme.hot.opacity(music.track?.playing == true ? 0.45 : 0), radius: 12)
        }
        .buttonStyle(.plain).accessibilityLabel("Open the music app")
    }

    private var words: some View {
        VStack(alignment: size == .small ? .center : .leading, spacing: 1) {
            Text(music.track?.title ?? "Nothing Playing").loud(size == .small ? 12 : 15, .bold).lineLimit(1)
            Text(music.track?.artist ?? "Start Music or Spotify").quiet(size == .small ? 10 : 12).lineLimit(1)
        }
    }

    @ViewBuilder private var place: some View {
        if let track = music.track, track.length > 0 {
            TimelineView(.periodic(from: .now, by: track.playing ? 1 : 3600)) { time in
                VStack(spacing: 3) {
                    DotBar(value: track.now(time.date) / track.length, count: 30)
                        // Click anywhere on the line to go there.
                        .overlay(GeometryReader { box in
                            Color.clear.contentShape(Rectangle().inset(by: -5))
                                .gesture(DragGesture(minimumDistance: 0).onEnded { music.go(to: Double($0.location.x / max(1, box.size.width))) })
                        })
                    HStack {
                        Text(Clock.left(floor(track.now(time.date)))).quiet(9.5)
                        Spacer()
                        Text(Clock.left(track.length)).quiet(9.5)
                    }
                }
            }
        }
    }

    private func buttons(_ d: CGFloat, gap: CGFloat = 8) -> some View {
        let jump = live.choices.skipSeconds
        return HStack(spacing: gap) {
            Button { music.skip(-jump) } label: { Image(systemName: "gobackward.\(jump)") }
                .buttonStyle(DropButton(size: d)).accessibilityLabel("Back \(jump) seconds")
            Button { music.back() } label: { Image(systemName: "backward.fill") }.buttonStyle(DropButton(size: d)).accessibilityLabel("Back")
            Button { music.toggle() } label: { Image(systemName: music.track?.playing == true ? "pause.fill" : "play.fill") }
                .buttonStyle(DropButton(size: d + 6, on: true)).accessibilityLabel("Play or pause")
            Button { music.next() } label: { Image(systemName: "forward.fill") }.buttonStyle(DropButton(size: d)).accessibilityLabel("Next")
            Button { music.skip(jump) } label: { Image(systemName: "goforward.\(jump)") }
                .buttonStyle(DropButton(size: d)).accessibilityLabel("Forward \(jump) seconds")
        }
    }
}

struct PhotoCard: View {
    @ObservedObject private var live = Live.shared
    @State private var picture: NSImage?

    var body: some View {
        GeometryReader { box in
            ZStack {
                if let picture = picture {
                    Image(nsImage: picture).resizable().aspectRatio(contentMode: .fill)
                        .frame(width: box.size.width, height: box.size.height).clipped()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 24)).foregroundColor(Ink.muted)
                        Text("Choose a folder in the settings.").quiet(11).multilineTextAlignment(.center)
                    }
                    .frame(width: box.size.width, height: box.size.height)
                }
            }
        }
        .task(id: live.choices.photoFolder) {
            while !Task.isCancelled {
                let folder = live.choices.photoFolder
                let new = await Task.detached(priority: .utility) { Thumb.random(folder) }.value
                picture = new
                try? await Task.sleep(nanoseconds: 300_000_000_000)
            }
        }
    }
}

/// Small versions of pictures.
enum Thumb {
    /// Reads a small version, so a folder full of large photos costs hardly any memory.
    static func random(_ folder: String) -> NSImage? {
        guard !folder.isEmpty, let names = try? FileManager.default.contentsOfDirectory(atPath: folder) else { return nil }
        let kinds = ["jpg", "jpeg", "png", "heic", "webp", "tiff"]
        guard let name = names.filter({ kinds.contains(($0 as NSString).pathExtension.lowercased()) }).randomElement() else { return nil }
        return make(URL(fileURLWithPath: folder).appendingPathComponent(name), 760)
    }

    static func make(_ url: URL, _ side: Int) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side,
            kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCache: false,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}

/// The camera runs only while this view exists, and nothing is ever recorded.
struct MirrorCard: View {
    @State private var allowed = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    @State private var on = false

    var body: some View {
        ZStack {
            if allowed && on {
                CameraView()
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "person.crop.square.fill").font(.system(size: 28)).foregroundColor(Ink.muted)
                    Button(allowed ? "Look" : "Allow Camera…") {
                        if allowed { on = true; return }
                        AVCaptureDevice.requestAccess(for: .video) { yes in
                            DispatchQueue.main.async {
                                allowed = yes
                                on = yes
                            }
                        }
                    }
                    .buttonStyle(PillButton(on: true))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDisappear { on = false }
    }
}

struct CameraView: NSViewRepresentable {
    final class Eye: NSView {
        let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "local.gimbal.camera")

        func start() {
            wantsLayer = true
            let picture = AVCaptureVideoPreviewLayer(session: session)
            picture.videoGravity = .resizeAspectFill
            layer = picture
            picture.connection?.automaticallyAdjustsVideoMirroring = false
            queue.async { [session] in
                guard let camera = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: camera) else { return }
                session.beginConfiguration()
                session.sessionPreset = .medium
                if session.canAddInput(input) { session.addInput(input) }
                session.commitConfiguration()
                session.startRunning()
                DispatchQueue.main.async {
                    if picture.connection?.isVideoMirroringSupported == true { picture.connection?.isVideoMirrored = true }
                }
            }
        }

        func stop() { queue.async { [session] in session.stopRunning() } }
    }

    func makeNSView(context: Context) -> Eye {
        let eye = Eye()
        eye.start()
        return eye
    }

    func updateNSView(_ eye: Eye, context: Context) {}
    static func dismantleNSView(_ eye: Eye, coordinator: ()) { eye.stop() }
}

/// A ring with a figure in it and a name below.
struct RingFigure: View {
    let value: Double
    let text: String
    let name: String

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                DotRing(value: value, count: 24, dot: 3.2)
                Text(text).font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(Ink.sand)
            }
            Text(name).quiet(10)
        }
    }
}

struct BatteryCard: View {
    @ObservedObject private var power = Power.shared
    @ObservedObject private var probe = Probe.shared
    let size: GadgetSize

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                ZStack {
                    DotRing(value: Double(power.percent ?? 0) / 100)
                    VStack(spacing: 1) {
                        if power.plugged { Image(systemName: "bolt.fill").font(.system(size: 11)).foregroundColor(Theme.shared.hot) }
                        Text(power.percent.map { "\($0)%" } ?? "–").font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(Ink.sand)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                Text(power.line).quiet(10.5)
            }
            if size != .small {
                VStack(alignment: .leading, spacing: 7) {
                    if probe.devices.isEmpty { Text("Connected mice, keyboards and headphones show up here.").quiet(11) }
                    ForEach(probe.devices.prefix(4)) { device in DeviceRow(device: device) }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
        .modifier(Looks(gadget: .devices))
    }
}

struct DeviceRow: View {
    let device: DeviceCharge

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: device.symbol).font(.system(size: 11)).foregroundColor(Theme.shared.hot).frame(width: 14)
                Text(device.name).loud(11.5).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(device.percent)%").font(.system(size: 11.5, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand)
            }
            DotBar(value: Double(device.percent) / 100, count: 22)
        }
    }
}

struct DevicesCard: View {
    @ObservedObject private var probe = Probe.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CardHead(gadget: .devices)
            if probe.devices.isEmpty { Text("No device with a battery is connected.").quiet(11.5) }
            ForEach(probe.devices.prefix(3)) { device in DeviceRow(device: device) }
            Spacer(minLength: 0)
        }
        .modifier(Looks(gadget: .devices))
    }
}

struct SoundCard: View {
    @ObservedObject private var speaker = Speaker.shared

    var body: some View {
        VStack(spacing: 10) {
            CardHead(gadget: .sound, end: "\(Int((speaker.level * 100).rounded()))%")
            Spacer(minLength: 0)
            GlassSlider(value: Binding(get: { speaker.level }, set: { speaker.set($0) }), symbol: Speaker.symbol(speaker.level))
            HStack(spacing: 8) {
                ForEach([0.0, 0.5, 1.0], id: \.self) { level in
                    Button { speaker.set(level) } label: {
                        if level == 0 { Image(systemName: "speaker.slash.fill") } else { Text("\(Int(level * 100))") }
                    }
                    .buttonStyle(PillButton()).accessibilityLabel(level == 0 ? "Mute" : "\(Int(level * 100)) percent")
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A thick glass slider, like a tube that fills up.
struct GlassSlider: View {
    @ObservedObject private var theme = Theme.shared
    @Binding var value: Double
    let symbol: String

    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .leading) {
                Capsule(style: .circular).fill(Color.white.opacity(0.1))
                Capsule(style: .circular).fill(LinearGradient(colors: [theme.warm, theme.hot], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(box.size.height, box.size.width * CGFloat(value)))
                Capsule(style: .circular).strokeBorder(LinearGradient(colors: [Color.white.opacity(0.5), Color.white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundColor(Ink.sand).padding(.leading, 11)
            }
            .contentShape(Capsule(style: .circular))
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                value = min(1, max(0, Double(drag.location.x / max(1, box.size.width))))
            })
        }
        .frame(height: 34)
        .accessibilityElement().accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { value = min(1, max(0, value + ($0 == .increment ? 0.1 : -0.1))) }
    }
}

struct AwakeCard: View {
    @ObservedObject private var hub = Hub.shared

    var body: some View {
        VStack(spacing: 9) {
            Image(systemName: hub.awakeUntil == nil ? "cup.and.saucer" : "cup.and.saucer.fill")
                .font(.system(size: 26, weight: .semibold)).foregroundColor(hub.awakeUntil == nil ? Ink.muted : Theme.shared.hot)
            TimelineView(.everyMinute) { time in
                Text(line(time.date)).loud(12.5)
            }
            if hub.awakeUntil == nil {
                HStack(spacing: 5) {
                    Button("30m") { hub.stayAwake(minutes: 30) }.buttonStyle(PillButton())
                    Button("2h") { hub.stayAwake(minutes: 120) }.buttonStyle(PillButton())
                    Button("On") { hub.stayAwake(minutes: 0) }.buttonStyle(PillButton(on: true))
                }
            } else {
                Button("Let It Sleep") { hub.sleepAgain() }.buttonStyle(PillButton(on: true))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func line(_ now: Date) -> String {
        guard let until = hub.awakeUntil else { return "Keep Awake" }
        return until == .distantFuture ? "Awake Until You Stop" : "Awake For " + Clock.words(max(60, until.timeIntervalSince(now)))
    }
}

struct ActivityCard: View {
    @ObservedObject private var pulse = Pulse.shared
    let size: GadgetSize

    var body: some View {
        Group {
            if size == .small {
                VStack(alignment: .leading, spacing: 6) {
                    CardHead(gadget: .activity, end: "\(Int((pulse.cpu * 100).rounded()))%")
                    DotGraph(values: pulse.cpuPast)
                    HStack {
                        Text("Memory").quiet(10.5)
                        Spacer()
                        Text("\(Int((pulse.memory * 100).rounded()))%").loud(11)
                    }
                    DotBar(value: pulse.memory)
                }
            } else {
                HStack(spacing: 14) {
                    RingFigure(value: pulse.cpu, text: "\(Int((pulse.cpu * 100).rounded()))%", name: "Processor")
                    RingFigure(value: pulse.memory, text: "\(Int((pulse.memory * 100).rounded()))%", name: "Memory")
                    RingFigure(value: pulse.graphics ?? 0, text: pulse.graphics.map { "\(Int(($0 * 100).rounded()))%" } ?? "–", name: "Graphics")
                }
            }
        }
        .needs(.load, .graphics)
    }
}

struct NetworkCard: View {
    @ObservedObject private var pulse = Pulse.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHead(gadget: .network)
            HStack {
                speed("arrow.down", pulse.down)
                Spacer(minLength: 4)
                speed("arrow.up", pulse.up)
            }
            DotGraph(values: pulse.downPast, top: max(50_000, pulse.downPast.max() ?? 0))
        }
        .needs(.network)
    }

    private func speed(_ symbol: String, _ value: Double) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.shared.hot)
            Text(Clock.bytes(value) + "/s").font(.system(size: 12, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct StorageCard: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 120)) { _ in
            let disk = Pulse.disk
            let used = 1 - disk.free / max(1, disk.total)
            VStack(alignment: .leading, spacing: 5) {
                CardHead(gadget: .storage)
                Spacer(minLength: 0)
                Text(Clock.bytes(disk.free)).font(.system(size: 25, weight: .bold, design: .rounded)).foregroundColor(Ink.sand).minimumScaleFactor(0.6).lineLimit(1)
                Text("Free Of \(Clock.bytes(disk.total))").quiet(11)
                DotBar(value: used)
            }
        }
    }
}

struct HealthCard: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { time in
            VStack(alignment: .leading, spacing: 7) {
                CardHead(gadget: .health)
                Text(Glance.healthLine).loud(14, .bold)
                fact("Running For", Clock.words(time.date.timeIntervalSince(Pulse.started)))
                fact("Memory", Pulse.pressure == 1 ? "Relaxed" : (Pulse.pressure == 2 ? "Busy" : "Full"))
                fact("Heat", heat)
                Spacer(minLength: 0)
            }
        }
    }

    private var heat: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Normal"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Too Hot"
        @unknown default: return "Unknown"
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).quiet(11)
            Spacer()
            Text(value).loud(11.5)
        }
    }
}

struct WifiCard: View {
    @ObservedObject private var pulse = Pulse.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            CardHead(gadget: .wifi)
            Spacer(minLength: 0)
            Text(pulse.signal.map { Glance.signalWord($0) } ?? "No Wi-Fi").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundColor(Ink.sand)
            Text(pulse.signal.map { "\($0) dBm · \(Int(pulse.speed)) Mbps" } ?? "Switched off or cable").quiet(11).lineLimit(1)
            DotBar(value: pulse.signal.map { Glance.signalPart($0) } ?? 0)
        }
        .needs(.wifi)
    }
}

struct HeatCard: View {
    @ObservedObject private var pulse = Pulse.shared

    var body: some View {
        HStack(spacing: 10) {
            RingFigure(value: (pulse.heat ?? 0) / 100, text: pulse.heat.map { "\(Int($0.rounded()))°" } ?? "–", name: "Processor")
            RingFigure(value: (pulse.fan ?? 0) / 6500, text: pulse.fan.map { "\(Int($0 / 100) * 100)" } ?? "–", name: "Fan, RPM")
        }
        .needs(.heat)
    }
}

struct LockCard: View {
    var body: some View {
        HStack(spacing: 12) {
            act("Lock", "lock.fill", PadAction(.lockScreen))
            act("Sleep Display", "moon.fill", PadAction(.sleepDisplay))
        }
        .frame(maxHeight: .infinity)
    }

    private func act(_ name: String, _ symbol: String, _ action: PadAction) -> some View {
        VStack(spacing: 6) {
            Button { Actions.run(action) } label: { Image(systemName: symbol) }.buttonStyle(DropButton(size: 50)).accessibilityLabel(name)
            Text(name).quiet(10.5).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

struct LookCard: View {
    @State private var dark = Appearance.isDark

    var body: some View {
        VStack(spacing: 8) {
            Button {
                Appearance.toggle()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dark = Appearance.isDark }
            } label: { Image(systemName: dark ? "moon.fill" : "sun.max.fill") }
                .buttonStyle(DropButton(size: 62, on: !dark)).accessibilityLabel("Change between light and dark")
            Text(dark ? "Dark" : "Light").loud(12.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LauncherCard: View {
    @ObservedObject private var live = Live.shared

    var body: some View {
        let apps = live.choices.favorites.prefix(8)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: apps.count > 4 ? 4 : 2), spacing: 8) {
            ForEach(Array(apps), id: \.self) { id in
                Button { AppIcon.open(id) } label: {
                    if let icon = AppIcon.image(id) { Image(nsImage: icon).resizable().frame(width: 52, height: 52) }
                }
                .buttonStyle(.plain).help(AppIcon.name(id)).accessibilityLabel(AppIcon.name(id))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Icons and names of apps, remembered so they are read only once.
enum AppIcon {
    private static var icons: [String: NSImage] = [:]

    static func url(_ id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    static func image(_ id: String) -> NSImage? {
        if let known = icons[id] { return known }
        guard let url = url(id) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 128, height: 128)
        icons[id] = icon
        return icon
    }

    static func name(_ id: String) -> String {
        guard let url = url(id) else { return id }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    static func open(_ id: String) {
        guard let url = url(id) else { return }
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: how, completionHandler: nil)
    }
}
