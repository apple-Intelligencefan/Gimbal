import AppKit
import SwiftUI

/// Draws the small pictures in the background, a few at a time.
final class WallThumbs {
    static let shared = WallThumbs()
    private let ready = NSCache<NSString, NSImage>()
    private let line: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        return queue
    }()

    func known(_ wall: WallID) -> NSImage? { ready.object(forKey: wall.text as NSString) }

    func draw(_ wall: WallID, done: @escaping (NSImage) -> Void) {
        line.addOperation { [ready] in
            guard let image = Painter.image(wall, width: 384, height: 240) else { return }
            let picture = NSImage(cgImage: image, size: NSSize(width: 192, height: 120))
            ready.setObject(picture, forKey: wall.text as NSString)
            DispatchQueue.main.async { done(picture) }
        }
    }
}

struct WallPicture: View {
    let wall: WallID
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Ink.veil.opacity(0.06)
            if let image = image ?? WallThumbs.shared.known(wall) { Image(nsImage: image).resizable().aspectRatio(contentMode: .fill) }
        }
        .aspectRatio(1.6, contentMode: .fit)
        .clipped()
        .onAppear {
            guard image == nil else { return }
            if let known = WallThumbs.shared.known(wall) { image = known } else { WallThumbs.shared.draw(wall) { image = $0 } }
        }
    }
}

struct WallpapersPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var motif = 0
    @State private var onlyLiked = false
    private let columns = [GridItem(.adaptive(minimum: 178), spacing: 14)]

    private var list: [WallID] {
        if onlyLiked { return model.config.parts.wallpapers.favorites.compactMap { WallID($0) } }
        return Painter.palettes.indices.map { WallID(motif: motif, palette: $0, seed: seed) }
    }

    /// Every motif can fall out in endless ways.
    @State private var seeds: [Int: Int] = [:]
    private var seed: Int { seeds[motif] ?? 1 }

    var body: some View {
        let walls = $model.config.parts.wallpapers
        LazyVStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ChoiceRow(title: "Changes By Itself", items: Shuffle.allCases, name: { $0.title }, choice: walls.shuffle)
                    SwitchRow(title: "Only Favorites", line: "Picks from the ones with a star.", on: walls.onlyFavorites)
                    SwitchRow(title: "Light And Dark Pairs", line: "The same picture in light colors by day and dark colors at night, together with your Mac.", on: walls.pairs)
                    SwitchRow(title: "Every Space", line: "The same wallpaper on every desktop.", on: walls.everySpace)
                }
            }
            Wrap {
                ForEach(Painter.motifs.indices, id: \.self) { i in
                    Button(Painter.motifs[i]) {
                        onlyLiked = false
                        motif = i
                    }
                    .buttonStyle(PillButton(on: !onlyLiked && motif == i))
                }
                Button { onlyLiked = true } label: { Image(systemName: "star.fill") }.buttonStyle(PillButton(on: onlyLiked)).accessibilityLabel("Favorites")
            }
            if list.isEmpty { Text("Click the star on a wallpaper you like.").font(.system(size: 13)).foregroundColor(Ink.muted) }
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Array(list.enumerated()), id: \.element) { i, wall in card(wall).arrive(i < 12 ? i : -1, rise: 12) }
            }
            HStack(spacing: 10) {
                Button("Draw New Ones") { seeds[motif] = seed % 999 + 1 }.buttonStyle(SoftButton(color: model.hot, strong: true)).disabled(onlyLiked)
                Button("My Own Picture…", action: choose).buttonStyle(SoftButton(color: model.hot))
                Spacer()
                Text("Gimbal draws these itself, sharp on every display.").font(.system(size: 11.5)).foregroundColor(Ink.muted)
            }
        }
    }

    private func card(_ wall: WallID) -> some View {
        let chosen = model.config.parts.wallpapers.current == wall.text
        let liked = model.config.parts.wallpapers.favorites.contains(wall.text)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                Haptic.tap(.line)
                withAnimation(Theme.shared.spring) { model.config.parts.wallpapers.current = wall.text }
            } label: {
                WallPicture(wall: wall).id(wall).clipShape(shape)
                    .overlay(shape.strokeBorder(chosen ? model.hot : Ink.veil.opacity(0.18), lineWidth: chosen ? 3 : 1))
                    .contentShape(shape)
            }
            .buttonStyle(.plain).lifts(1.03).accessibilityLabel(wall.title).accessibilityAddTraits(chosen ? .isSelected : [])
            HStack {
                Text(Painter.palettes[wall.palette].name).font(.system(size: 12, weight: .semibold)).foregroundColor(chosen ? model.hot : Ink.sand)
                Spacer()
                Button {
                    if liked { model.config.parts.wallpapers.favorites.removeAll { $0 == wall.text } } else { model.config.parts.wallpapers.favorites.append(wall.text) }
                } label: { Image(systemName: liked ? "star.fill" : "star").foregroundColor(liked ? model.hot : Ink.muted).pops(liked, 1.5) }
                    .buttonStyle(.plain).ticks(liked).accessibilityLabel(liked ? "Remove From Favorites" : "Add To Favorites")
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { model.config.parts.wallpapers.current = url.path }
    }
}
