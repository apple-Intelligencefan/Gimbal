import CoreGraphics
import Foundation
import ImageIO

/// The name of one drawn wallpaper: a motif, a palette and a number that decides how it falls out.
struct WallID: Hashable, Identifiable {
    var motif: Int
    var palette: Int
    var seed: Int

    var id: String { text }
    var text: String { "\(Painter.motifs[motif])-\(palette)-\(seed)" }
    var title: String { "\(Painter.motifs[motif]), \(Painter.palettes[palette].name)" }
    var dark: Bool { Painter.palettes[palette].dark }

    init(motif: Int, palette: Int, seed: Int = 1) {
        self.motif = motif
        self.palette = palette
        self.seed = seed
    }

    init?(_ text: String) {
        let parts = text.split(separator: "-").map(String.init)
        guard parts.count == 3, let motif = Painter.motifs.firstIndex(of: parts[0]), let palette = Int(parts[1]),
              Painter.palettes.indices.contains(palette), let seed = Int(parts[2]), (1...999).contains(seed) else { return nil }
        self.init(motif: motif, palette: palette, seed: seed)
    }

    /// The same drawing in the colors for the other half of the day.
    var partner: WallID {
        let pairs = [0: 8, 8: 0, 3: 10, 10: 3, 1: 9, 9: 1, 4: 11, 11: 4, 5: 12, 12: 5, 7: 14, 14: 7, 6: 13, 13: 6, 15: 20, 20: 15, 16: 21, 21: 16, 17: 22, 22: 17, 18: 23, 23: 18]
        return WallID(motif: motif, palette: pairs[palette] ?? palette, seed: seed)
    }

    static let all: [WallID] = Painter.motifs.indices.flatMap { m in Painter.palettes.indices.map { WallID(motif: m, palette: $0) } }
}

/// Draws every wallpaper from a few numbers, sharp at any size. Nothing is downloaded and no picture is stored in the app.
enum Painter {
    struct Tone: Equatable {
        var r: Double, g: Double, b: Double

        init(_ hex: String) {
            let v = UInt32(hex, radix: 16) ?? 0
            r = Double(v >> 16 & 0xFF) / 255
            g = Double(v >> 8 & 0xFF) / 255
            b = Double(v & 0xFF) / 255
        }

        func to(_ o: Tone, _ t: Double) -> Tone {
            var out = self
            out.r += (o.r - r) * t
            out.g += (o.g - g) * t
            out.b += (o.b - b) * t
            return out
        }

        func at(_ alpha: Double) -> CGColor {
            CGColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(min(1, max(0, alpha))))
        }

        static let white = Tone("FFFFFF")
    }

    struct Palette5 {
        let name: String, dark: Bool
        let top: Tone, mid: Tone, glow: Tone, near: Tone, accent: Tone

        init(_ name: String, _ dark: Bool, _ top: String, _ mid: String, _ glow: String, _ near: String, _ accent: String) {
            self.name = name
            self.dark = dark
            self.top = Tone(top)
            self.mid = Tone(mid)
            self.glow = Tone(glow)
            self.near = Tone(near)
            self.accent = Tone(accent)
        }

        /// The sun is always brighter than the sky behind it.
        var sun: Tone { dark ? accent.to(.white, 0.55) : glow.to(.white, 0.75) }
    }

    static let motifs = ["Ridges", "Dunes", "Ocean", "Aurora", "Moonrise", "Orbit", "Launch", "Dot Matrix", "Silk", "Glass"] + Pen.motifs

    static let palettes = [
        Palette5("Ember", true, "120908", "4A1812", "E5402B", "0A0504", "F0A06A"),
        Palette5("Copper", true, "15100D", "4E2C1C", "D98A5B", "0C0705", "F6D3B0"),
        Palette5("Red Planet", true, "1C0906", "6E2614", "E98B52", "140503", "FFD9A8"),
        Palette5("Polar", true, "04070F", "0F2747", "4F9AD6", "02040A", "BFE6FF"),
        Palette5("Violet", true, "0E081E", "3C2068", "D67BB4", "080412", "FBD0E6"),
        Palette5("Lime", true, "060D08", "153421", "86BF62", "030704", "E4F7B8"),
        Palette5("Midnight", true, "050713", "131B40", "5B6FCB", "03040B", "D3DAFF"),
        Palette5("Graphite", true, "0A0A0B", "26272B", "8D9096", "050506", "F2F2F2"),
        Palette5("Dawn", false, "F1CDB4", "F4AE84", "FFF0D6", "8E4630", "E5402B"),
        Palette5("Sand", false, "EBD9C1", "DDB78B", "FFF4E0", "85593A", "D98A5B"),
        Palette5("Frost", false, "C9DEEC", "A3C6DD", "FFFFFF", "476E8C", "5FA9DB"),
        Palette5("Blossom", false, "F1D3DE", "E5A9C1", "FFF1F5", "824660", "D67BB4"),
        Palette5("Meadow", false, "DDEACA", "B1CD8E", "FCFFF0", "4B6A35", "86BF62"),
        Palette5("Lagoon", false, "C5E6E6", "7FC4C6", "F8FFFF", "28646A", "3FA8AC"),
        Palette5("Haze", false, "DEDEE3", "B9BBC4", "FFFFFF", "5F626C", "8D9096"),
        Palette5("Abyss", true, "04100F", "0C3A3C", "3FB8AF", "020807", "C9FFF2"),
        Palette5("Rose Gold", true, "150C0D", "53282F", "E39A8C", "0B0506", "FFE1D2"),
        Palette5("Neon", true, "0B0620", "3A1470", "FF4FA3", "060312", "5DE8FF"),
        Palette5("Gold", true, "100C05", "453414", "E9B44C", "080602", "FFEFC2"),
        Palette5("Crimson", true, "12050A", "5A0F26", "F0325A", "090206", "FFC2B8"),
        Palette5("Mint", false, "CDEBDD", "93D2B7", "F5FFF9", "2F6B55", "2FA57C"),
        Palette5("Peach", false, "FBDCCB", "F6B596", "FFF6EC", "96503A", "F0705A"),
        Palette5("Lilac", false, "DCD3F0", "B7A5E0", "FAF6FF", "56427F", "8E6AD8"),
        Palette5("Sunlight", false, "F8E8BC", "F0CE76", "FFFDF0", "8A6420", "E89A1E"),
    ]

    /// `fine` draws with more shades and mixes them, so a dark sky shows no stripes.
    static func image(_ wall: WallID, width: Int, height: Int, fine: Bool = false) -> CGImage? {
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let bits = fine ? 16 : 8
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: bits, bytesPerRow: 0, space: space,
            bitmapInfo: (fine ? CGBitmapInfo.byteOrder16Little.rawValue : 0) | CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Counts from the top, which is how the drawings were designed.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        let motif = motifs[wall.motif]
        if Pen.motifs.contains(motif) {
            context.clip(to: CGRect(x: 0, y: 0, width: width, height: height))
            Pen(context, wall, Double(width), Double(height)).draw(motif)
        } else {
            Brush(context, wall, Double(width), Double(height)).draw()
        }
        return fine ? mixed(context, width, height, space) : context.makeImage()
    }

    private static func mixed(_ context: CGContext, _ width: Int, _ height: Int, _ space: CGColorSpace) -> CGImage? {
        guard let raw = context.data else { return context.makeImage() }
        let row = context.bytesPerRow / 2
        let from = raw.bindMemory(to: UInt16.self, capacity: row * height)
        var out = [UInt8](repeating: 255, count: width * height * 4)
        var noise: UInt32 = 2_463_534_242
        out.withUnsafeMutableBufferPointer { to in
            for y in 0..<height {
                var a = y * row, b = y * width * 4
                for _ in 0..<width {
                    noise ^= noise << 13
                    noise ^= noise >> 17
                    noise ^= noise << 5
                    let grain = noise & 0xFF
                    to[b] = UInt8(min(255, (UInt32(from[a]) * 255 / 257 + grain) >> 8))
                    to[b + 1] = UInt8(min(255, (UInt32(from[a + 1]) * 255 / 257 + grain) >> 8))
                    to[b + 2] = UInt8(min(255, (UInt32(from[a + 2]) * 255 / 257 + grain) >> 8))
                    a += 4
                    b += 4
                }
            }
        }
        guard let data = CGDataProvider(data: Data(out) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil,
            shouldInterpolate: true, intent: .defaultIntent)
    }

    static func write(_ image: CGImage, to file: URL) -> Bool {
        guard let to = CGImageDestinationCreateWithURL(file as CFURL, "public.jpeg" as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(to, image, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
        return CGImageDestinationFinalize(to)
    }
}

/// Holds the pen for one drawing.
private final class Brush {
    typealias Tone = Painter.Tone
    typealias Stop = (Double, CGColor)
    private let g: CGContext, W: Double, H: Double, u: Double
    private let p: Painter.Palette5, motif: String
    private var state: UInt32
    private let space = CGColorSpace(name: CGColorSpace.sRGB)
    private let turn = 2 * Double.pi

    init(_ context: CGContext, _ wall: WallID, _ width: Double, _ height: Double) {
        g = context
        W = width
        H = height
        u = height / 100
        p = Painter.palettes[wall.palette]
        motif = Painter.motifs[wall.motif]
        state = UInt32(truncatingIfNeeded: wall.seed * 7919 + wall.palette * 131 + wall.motif * 17 + 1)
    }

    /// The same number always gives the same drawing.
    private func r() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t = t ^ (t &+ ((t ^ (t >> 7)) &* (t | 61)))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    func draw() {
        switch motif {
        case "Ridges": ridges()
        case "Dunes": dunes()
        case "Ocean": ocean()
        case "Aurora": aurora()
        case "Moonrise": moonrise()
        case "Orbit": orbit()
        case "Launch": launch()
        case "Dot Matrix": dots()
        case "Silk": silk()
        default: glass()
        }
    }

    // MARK: Tools

    private func gradient(_ stops: [Stop]) -> CGGradient? {
        CGGradient(colorsSpace: space, colors: stops.map { $0.1 } as CFArray, locations: stops.map { CGFloat($0.0) })
    }

    private let everywhere: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

    /// A straight blend, inside `path` or over the whole picture.
    private func blend(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ stops: [Stop], in path: CGPath? = nil) {
        guard let colors = gradient(stops) else { return }
        g.saveGState()
        if let path = path {
            g.addPath(path)
            g.clip()
        }
        g.drawLinearGradient(colors, start: CGPoint(x: x0, y: y0), end: CGPoint(x: x1, y: y1), options: everywhere)
        g.restoreGState()
    }

    private func glow(_ x: Double, _ y: Double, _ radius: Double, _ stops: [Stop], from inner: Double = 0) {
        guard let colors = gradient(stops) else { return }
        let middle = CGPoint(x: x, y: y)
        g.drawRadialGradient(
            colors, startCenter: middle, startRadius: CGFloat(inner), endCenter: middle, endRadius: CGFloat(radius), options: [.drawsBeforeStartLocation])
    }

    private func circle(_ x: Double, _ y: Double, _ radius: Double, _ color: CGColor) {
        g.setFillColor(color)
        g.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func waves(_ count: Int, _ rough: Double) -> (Double) -> Double {
        var list: [(f: Double, shift: Double, size: Double)] = []
        for i in 0..<count {
            let f = 0.6 + pow(1.85, Double(i)) * (0.8 + r() * 0.5)
            list.append((f, r() * turn, pow(rough, Double(i))))
        }
        let total = list.reduce(0) { $0 + $1.size }
        let twoPi = turn
        return { x in
            var sum = 0.0
            for w in list { sum += sin(x * w.f * twoPi + w.shift) * w.size }
            return sum / total
        }
    }

    private func hill(_ y: Double, _ size: Double, _ f: (Double) -> Double) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: H))
        let steps = 360
        for i in 0...steps {
            let x = Double(i) / Double(steps)
            path.addLine(to: CGPoint(x: W * x, y: y + f(x) * size))
        }
        path.addLine(to: CGPoint(x: W, y: H))
        path.closeSubpath()
        return path
    }

    /// Mountains point up: the wave is folded, so its tops are sharp.
    private func sharp(_ f: @escaping (Double) -> Double, _ much: Double) -> (Double) -> Double {
        { x in -abs(f(x)) * much + 0.4 }
    }

    private func stars(_ count: Int, _ low: Double, _ strength: Double) {
        let color = p.dark ? Tone.white : p.accent
        for _ in 0..<count {
            let x = r() * W
            let y = pow(r(), 1.4) * low
            let size = (0.05 + r() * r() * 0.22) * u
            circle(x, y, size, color.at(strength * (0.25 + r() * 0.75)))
        }
    }

    private func sky(_ horizon: Double) {
        let low = p.mid.to(p.glow, 0.8).at(1)
        blend(0, 0, 0, H, [(0, p.top.at(1)), (horizon * 0.62, p.mid.at(1)), (horizon, low), (1, low)])
    }

    // MARK: Motifs

    private func ridges() {
        sky(0.66)
        if p.dark { stars(150, H * 0.5, 0.8) }
        let sx = W * (0.25 + r() * 0.5), sy = H * (0.46 + r() * 0.1)
        glow(sx, sy, H * 0.7, [(0, p.glow.at(0.75)), (0.25, p.glow.at(0.32)), (1, p.glow.at(0))])
        circle(sx, sy, H * 0.032, p.sun.at(0.97))
        for i in 0..<7 {
            let t = Double(i) / 6
            let f = sharp(waves(7, 0.62), 1.5)
            let y = H * (0.55 + 0.4 * t)
            let path = hill(y, H * (0.10 - 0.03 * t), f)
            let high = p.mid.to(p.glow, 0.62).to(p.near, pow(t, 0.8))
            let low = p.mid.to(p.glow, 0.8).to(p.near, pow(t, 0.9) * 0.94)
            blend(0, y - H * 0.12, 0, y + H * 0.25, [(0, high.at(1)), (1, low.at(1))], in: path)
        }
    }

    private func dunes() {
        sky(0.55)
        glow(W * (0.2 + r() * 0.6), H * 0.4, H * 0.8, [(0, p.glow.at(0.6)), (1, p.glow.at(0))])
        if p.dark { stars(110, H * 0.4, 0.7) }
        for i in 0..<6 {
            let t = Double(i) / 5
            let f = waves(2, 0.35)
            let y = H * (0.48 + 0.46 * t), size = H * (0.07 + 0.05 * t)
            let stops: [Stop] = [
                (0, p.glow.to(p.accent, 0.35).to(p.near, t * 0.55).at(1)),
                (0.32, p.mid.to(p.near, 0.25 + t * 0.45).at(1)),
                (1, p.mid.to(p.near, 0.5 + t * 0.5).at(1)),
            ]
            blend(0, y - H * 0.1, W * 0.25, y + H * 0.32, stops, in: hill(y, size, f))
            let crest = CGMutablePath()
            for k in 0...240 {
                let x = Double(k) / 240
                let spot = CGPoint(x: W * x, y: y + f(x) * size)
                if k == 0 { crest.move(to: spot) } else { crest.addLine(to: spot) }
            }
            g.addPath(crest)
            g.setLineWidth(CGFloat(u * 0.18))
            g.setStrokeColor(p.accent.to(.white, 0.3).at(0.5 - 0.05 * Double(i)))
            g.strokePath()
        }
    }

    private func ocean() {
        let line = H * (0.42 + r() * 0.1)
        sky(line / H)
        if p.dark { stars(130, line * 0.8, 0.8) }
        let sx = W * (0.3 + r() * 0.4)
        glow(sx, line, H * 0.62, [(0, p.glow.at(0.85)), (0.3, p.glow.at(0.3)), (1, p.glow.at(0))])
        g.saveGState()
        g.clip(to: CGRect(x: 0, y: 0, width: W, height: line))
        circle(sx, line - H * 0.012, H * 0.06, p.sun.at(1))
        g.restoreGState()
        let water = CGPath(rect: CGRect(x: 0, y: line, width: W, height: H - line), transform: nil)
        blend(0, line, 0, H, [
            (0, p.mid.to(p.glow, 0.45).at(1)), (0.3, p.mid.to(p.near, 0.35).at(1)), (1, p.near.at(1)),
        ], in: water)
        let shine = p.dark ? p.accent.to(.white, 0.45) : Tone.white
        for _ in 0..<1300 {
            let t = pow(r(), 1.6)
            let y = line + t * (H - line)
            let away = (r() + r() + r() - 1.5) * W * (0.03 + t * 0.22)
            let near = away / (W * (0.03 + t * 0.12))
            let lit = exp(-near * near)
            let inPath = r() < 0.55
            let x = inPath ? sx + away : r() * W
            let alpha = inPath ? 0.10 + 0.5 * lit * r() : 0.05 * r()
            let wide = W * (0.02 + t * 0.16) * 0.16 * (0.4 + r()), high = u * (0.03 + t * 0.16)
            g.setFillColor(shine.at(alpha))
            g.fillEllipse(in: CGRect(x: x - wide, y: y - high, width: wide * 2, height: high * 2))
        }
    }

    private func aurora() {
        blend(0, 0, 0, H, [(0, p.top.at(1)), (0.75, p.top.to(p.mid, 0.8).at(1)), (1, p.mid.to(p.glow, 0.3).at(1))])
        if p.dark { stars(220, H * 0.8, 0.85) }
        let tones = [p.glow, p.glow.to(p.accent, 0.6), p.glow.to(p.mid, 0.3)]
        for b in 0..<3 {
            let f = waves(4, 0.5), hue = tones[b], base = H * (0.40 + Double(b) * 0.13), B = Double(b)
            let count = 420, step = W / Double(420)
            g.saveGState()
            // Lights add up in a dark sky.
            if p.dark { g.setBlendMode(.plusLighter) }
            g.setShouldAntialias(false)
            for i in 0..<count {
                let x = Double(i) / Double(count), wave = f(x)
                let y = base + wave * H * 0.14
                let high = H * (0.30 + 0.16 * sin(x * 21 + B * 2) + 0.08 * sin(x * 57 + B))
                let beam = 0.45 + 0.55 * abs(sin(x * 33 + B * 1.7 + wave * 3))
                let alpha = (p.dark ? 0.42 : 0.3) * beam
                // Whole pixels, so two strips never leave a line between them.
                let left = (W * x).rounded(.down), right = (W * x + step).rounded(.down)
                let strip = CGPath(rect: CGRect(x: left, y: y - high, width: max(1, right - left), height: high + H * 0.03), transform: nil)
                blend(0, y - high, 0, y + H * 0.03, [
                    (0, hue.at(0)), (0.75, hue.at(alpha * 0.5)), (0.95, hue.to(.white, 0.25).at(alpha)), (1, hue.at(0)),
                ], in: strip)
            }
            g.restoreGState()
        }
        let low = p.dark ? p.near : p.mid
        for i in 0..<3 {
            let k = Double(i)
            let path = hill(H * (0.80 + k * 0.07), H * 0.07, sharp(waves(8, 0.62), 1.6))
            g.addPath(path)
            g.setFillColor(low.to(p.mid, 0.35).to(p.near, 0.3 + k * 0.35).at(1))
            g.fillPath()
        }
    }

    private func moonrise() {
        sky(0.8)
        if p.dark { stars(260, H * 0.75, 0.9) }
        let x = W * (0.3 + r() * 0.4), y = H * (0.30 + r() * 0.14), R = H * (0.11 + r() * 0.05)
        let halo = p.dark ? p.accent : p.glow
        glow(x, y, R * 4.6, [(0, halo.at(0.5)), (0.25, halo.at(0.22)), (1, halo.at(0))])
        g.saveGState()
        g.addEllipse(in: CGRect(x: x - R, y: y - R, width: R * 2, height: R * 2))
        g.clip()
        glow(x - R * 0.35, y - R * 0.4, R * 1.9, [
            (0, p.accent.to(.white, 0.8).at(1)), (0.6, p.accent.to(.white, 0.35).at(1)), (1, p.accent.to(p.mid, 0.5).at(1)),
        ])
        for _ in 0..<22 {
            let a = r() * turn, far = sqrt(r()) * R * 0.9, size = R * (0.04 + r() * r() * 0.24)
            circle(x + cos(a) * far, y + sin(a) * far, size, p.accent.to(p.mid, 0.55).at(0.16))
        }
        g.restoreGState()
        for i in 0..<5 {
            let t = Double(i) / 4, yy = H * (0.70 + 0.24 * t)
            let path = hill(yy, H * 0.07, sharp(waves(6, 0.55), 1.3))
            blend(0, yy - H * 0.08, 0, yy + H * 0.2, [
                (0, p.mid.to(p.glow, 0.3).to(p.near, t).at(1)), (1, p.mid.to(p.glow, 0.5).to(p.near, t * 0.9).at(1)),
            ], in: path)
        }
    }

    private func orbit() {
        blend(0, 0, W * 0.4, H, [
            (0, (p.dark ? p.near.to(p.top, 0.5) : p.top).at(1)), (1, (p.dark ? p.near : p.mid).at(1)),
        ])
        stars(p.dark ? 420 : 60, H, 0.9)
        let R = H * (1.5 + r() * 0.7), x = W * (0.25 + r() * 0.5), y = H * (0.60 + r() * 0.12) + R
        glow(x, y, R * 1.16, [
            (0, p.glow.to(.white, 0.35).at(0.95)), (0.12, p.glow.at(0.6)), (0.45, p.glow.at(0.16)), (1, p.glow.at(0)),
        ], from: R * 0.985)
        g.saveGState()
        g.addEllipse(in: CGRect(x: x - R, y: y - R, width: R * 2, height: R * 2))
        g.clip()
        if let colors = gradient([
            (0, p.near.at(1)), (0.72, p.near.to(p.mid, 0.45).at(1)), (0.95, p.mid.to(p.glow, 0.45).at(1)), (1, p.glow.to(.white, 0.25).at(1)),
        ]) {
            g.drawRadialGradient(
                colors, startCenter: CGPoint(x: x + R * 0.1, y: y - R * 0.12), startRadius: CGFloat(R * 0.5),
                endCenter: CGPoint(x: x, y: y), endRadius: CGFloat(R), options: everywhere)
        }
        g.setLineCap(.round)
        for _ in 0..<60 {
            let a = -Double.pi / 2 + (r() - 0.5) * 1.4, far = R * (0.72 + r() * 0.26)
            g.setStrokeColor(p.accent.to(.white, 0.3).at(0.04 + r() * 0.10))
            g.setLineWidth(CGFloat(u * (0.3 + r() * 1.6)))
            g.addArc(center: CGPoint(x: x, y: y), radius: CGFloat(far), startAngle: CGFloat(a), endAngle: CGFloat(a + 0.02 + r() * 0.12), clockwise: false)
            g.strokePath()
        }
        g.restoreGState()
        circle(W * (0.15 + r() * 0.7), H * (0.18 + r() * 0.2), u * 0.9, p.accent.to(.white, 0.5).at(1))
    }

    private func launch() {
        sky(0.86)
        if p.dark { stars(240, H * 0.8, 0.85) }
        let x0 = W * (0.2 + r() * 0.2), y0 = H * 0.88, x1 = W * (0.72 + r() * 0.2), y1 = H * 0.1
        let cx = x0 + W * 0.02, cy = H * 0.12
        func at(_ t: Double) -> CGPoint {
            let a = (1 - t) * (1 - t), b = 2 * (1 - t) * t, c = t * t
            return CGPoint(x: a * x0 + b * cx + c * x1, y: a * y0 + b * cy + c * y1)
        }
        glow(x0, y0, H * 0.55, [(0, p.glow.at(0.85)), (0.3, p.glow.at(0.3)), (1, p.glow.at(0))])
        let hot = p.dark ? p.accent.to(.white, 0.6) : Tone.white
        let trail: [(wide: Double, alpha: Double, tone: Tone)] = [
            (7, 0.035, p.glow), (3.2, 0.08, p.glow), (1.3, 0.3, p.accent.to(p.glow, 0.4)), (0.5, 1, hot),
        ]
        g.setLineCap(.round)
        let steps = 220
        for layer in trail {
            for i in 0..<steps {
                let t = Double(i) / Double(steps)
                g.setStrokeColor(layer.tone.at(min(1, layer.alpha * (1.15 - t * 0.85))))
                g.setLineWidth(CGFloat(u * layer.wide * (1 - t * 0.72)))
                g.move(to: at(t))
                g.addLine(to: at(Double(i + 1) / Double(steps)))
                g.strokePath()
            }
        }
        for _ in 0..<26 {
            let side = r() - 0.5, size = H * (0.02 + r() * 0.055)
            let high = y0 - r() * H * 0.03
            glow(x0 + side * W * 0.17, high, size * 1.6, [(0, p.accent.to(.white, 0.35).at(0.30)), (1, p.glow.at(0))])
        }
        g.addPath(hill(H * 0.90, H * 0.015, waves(5, 0.5)))
        g.setFillColor(p.near.at(1))
        g.fillPath()
        // The tower next to the pad.
        g.fill(CGRect(x: x0 - W * 0.018, y: H * 0.78, width: u * 0.7, height: H * 0.12))
        g.fill(CGRect(x: x0 - W * 0.018 - u * 0.6, y: H * 0.80, width: u * 1.9, height: u * 0.4))
    }

    private func dots() {
        blend(0, 0, W, H, [(0, p.top.at(1)), (1, (p.dark ? p.near : p.mid).at(1))])
        let f = waves(3, 0.6), q = waves(3, 0.6), gap = H / 46
        let calm = p.mid.to(p.glow, p.dark ? 0.18 : 0.35)
        var y = gap / 2
        while y < H {
            var x = gap / 2
            while x < W {
                let X = x / W, Y = y / H
                let phase = Y * 2.2 + f(X) * 0.9 + q(Y * 0.6 + X * 0.3) * 0.7
                let v = pow(0.5 + 0.5 * sin(phase * Double.pi * 1.7), 2.6)
                circle(x, y, gap * (0.10 + 0.34 * v), calm.to(p.glow.to(p.accent, v * 0.7), v).at(0.35 + 0.65 * v))
                x += gap
            }
            y += gap
        }
    }

    private func silk() {
        blend(0, 0, W, H, [(0, p.top.at(1)), (0.6, p.mid.at(1)), (1, (p.dark ? p.near : p.mid.to(p.glow, 0.5)).at(1))])
        let tones = [p.glow, p.accent, p.glow.to(p.mid, 0.4)]
        g.setLineWidth(CGFloat(u * 0.13))
        for b in 0..<3 {
            let a = waves(3, 0.45), z = waves(3, 0.45), y = H * (0.25 + Double(b) * 0.25), count = 150
            for i in 0..<count {
                let t = Double(i) / Double(count), bow = sin(t * Double.pi)
                g.setStrokeColor(tones[b].to(.white, 0.25 * bow).at((p.dark ? 0.22 : 0.3) * pow(max(0, bow), 1.5)))
                for k in 0...120 {
                    let x = Double(k) / 120
                    let spread = z(x * 0.8 + 0.1) * H * 0.26 + H * 0.04
                    let spot = CGPoint(x: W * x, y: y + a(x) * H * 0.22 + spread * (t - 0.5) * 2)
                    if k == 0 { g.move(to: spot) } else { g.addLine(to: spot) }
                }
                g.strokePath()
            }
        }
    }

    private func glass() {
        blend(0, 0, W, H, [(0, p.top.to(p.glow, 0.35).at(1)), (0.5, p.mid.at(1)), (1, p.near.at(1))])
        glow(W * (0.2 + r() * 0.6), H * (0.2 + r() * 0.4), H * 0.7, [(0, p.glow.at(0.85)), (1, p.glow.at(0))])
        glow(W * r(), H * (0.7 + r() * 0.3), H * 0.6, [(0, p.accent.at(0.45)), (1, p.accent.at(0))])
        for _ in 0..<9 {
            let w = H * (0.34 + r() * 0.5), x = W * (0.06 + r() * 0.88), y = H * (0.08 + r() * 0.84), a = (r() - 0.5) * 1.1
            let h = w * (0.32 + r() * 0.5), round = CGFloat(h * 0.32)
            g.saveGState()
            g.translateBy(x: CGFloat(x), y: CGFloat(y))
            g.rotate(by: CGFloat(a))
            let path = CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerWidth: round, cornerHeight: round, transform: nil)
            blend(-w / 2, -h / 2, w / 2, h / 2, [
                (0, Tone.white.at(p.dark ? 0.20 : 0.42)), (0.45, p.glow.at(0.10)), (1, p.near.at(p.dark ? 0.28 : 0.12)),
            ], in: path)
            let rim = path.copy(strokingWithWidth: CGFloat(u * 0.16), lineCap: .round, lineJoin: .round, miterLimit: 10)
            blend(-w / 2, -h / 2, w / 2, h / 2, [
                (0, Tone.white.at(0.75)), (0.5, Tone.white.at(0.06)), (1, Tone.white.at(0.4)),
            ], in: rim)
            g.restoreGState()
        }
    }
}
