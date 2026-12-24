import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The color as a picture: a sheet of paper or a wallpaper.
enum Sheets {
    static func a4(_ tint: Tint) -> Data? { draw(2480, 3508, dpi: 300) { fill($0, tint) } }

    static func wallpaper(_ tint: Tint, _ paper: ColorsModel.Paper, _ width: Int, _ height: Int) -> Data? {
        draw(width, height, dpi: 72) { page in
            fill(page, tint)
            let w = CGFloat(width), h = CGFloat(height)
            switch paper {
            case .plain: break
            case .glow:
                let hsv = tint.hsv
                let light = Tint(h: hsv.h, s: hsv.s * 0.8, v: min(1, hsv.v * 1.18 + 0.05)), dark = Tint(h: hsv.h, s: min(1, hsv.s * 1.06), v: hsv.v * 0.7)
                let colors = [color(light), color(tint), color(dark)] as CFArray
                if let blend = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.45, 1]) {
                    page.drawRadialGradient(blend, startCenter: CGPoint(x: w * 0.5, y: h * 1.02), startRadius: 0,
                                            endCenter: CGPoint(x: w * 0.5, y: h * 1.02), endRadius: h * 1.25, options: .drawsAfterEndLocation)
                }
            case .dots:
                // Like the rest of Gimbal: a field of dots that grow toward the camera.
                let step = h / 34, over: CGFloat = tint.wantsWhite ? 1 : 0
                for r in 0..<Int(h / step) + 1 {
                    for c in 0..<Int(w / step) + 1 {
                        let x = (CGFloat(c) + 0.5) * step, y = (CGFloat(r) + 0.5) * step
                        let near = max(0, 1 - hypot(x - w / 2, h - y) / (h * 1.1))
                        let size = step * (0.12 + 0.55 * near)
                        page.setFillColor(red: over, green: over, blue: over, alpha: 0.05 + 0.15 * near)
                        page.fillEllipse(in: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size))
                    }
                }
            }
        }
    }

    /// Never writes over a file that is already there.
    static func free(_ url: URL) -> URL {
        var out = url, n = 2
        while FileManager.default.fileExists(atPath: out.path) {
            out = url.deletingLastPathComponent().appendingPathComponent("\(url.deletingPathExtension().lastPathComponent) \(n).\(url.pathExtension)")
            n += 1
        }
        return out
    }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static func color(_ t: Tint) -> CGColor { CGColor(srgbRed: CGFloat(t.r), green: CGFloat(t.g), blue: CGFloat(t.b), alpha: 1) }

    private static func fill(_ page: CGContext, _ tint: Tint) {
        page.setFillColor(color(tint))
        page.fill(CGRect(x: 0, y: 0, width: page.width, height: page.height))
    }

    private static func draw(_ width: Int, _ height: Int, dpi: Int, _ paint: (CGContext) -> Void) -> Data? {
        guard let page = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                   bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        paint(page)
        let data = NSMutableData()
        guard let image = page.makeImage(), let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, image, [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }
}
