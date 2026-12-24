import AppKit
import SwiftUI

struct CargoRoot: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var jobs = FileJobs.shared

    var body: some View {
        HStack(spacing: 10) {
            CargoSide().frame(width: 200)
            VStack(spacing: 10) {
                switch model.room {
                case .overview: OverviewPage()
                case .pack: PackPage()
                case .unpack: UnpackPage()
                default: ListPage()
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(10)
        .background(back)
        .overlay { if let list = model.review { ReviewCard(list: list) } }
        .overlay(alignment: .bottom) { sign }
        .animation(theme.quick, value: model.room)
        .animation(theme.spring, value: model.review)
        .dressed(.cargo)
        .tint(theme.hot)
        .ignoresSafeArea()
    }

    private var back: some View {
        GeometryReader { box in
            ZStack {
                BlurBack(material: .underWindowBackground)
                (theme.skin(.cargo).paint.map { Color(nsColor: $0) } ?? Ink.back).opacity(theme.skin(.cargo).mode == .color ? 0.92 : 0.74)
                Circle().fill(RadialGradient(colors: [theme.hot.opacity(0.24), theme.hot.opacity(0)], center: .center, startRadius: 0, endRadius: box.size.width * 0.32))
                    .frame(width: box.size.width * 0.64, height: box.size.width * 0.64)
                    .position(x: box.size.width * 0.9, y: box.size.height)
                Circle().fill(RadialGradient(colors: [theme.warm.opacity(0.18), theme.warm.opacity(0)], center: .center, startRadius: 0, endRadius: box.size.width * 0.3))
                    .frame(width: box.size.width * 0.6, height: box.size.width * 0.6)
                    .position(x: box.size.width * 0.2, y: 0)
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private var sign: some View {
        if model.sweeping {
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.to.line").foregroundColor(theme.hot)
                Text("\(model.picked.count) Chosen, \(FileItem.size(model.pickedSize))").loud(13)
                Text("⌘+ Faster   ⌘− Slower   Let Go To Stop").quiet(11.5)
            }
            .padding(.horizontal, 18).frame(height: 40)
            .glass(Capsule(style: .circular), strong: true, lift: 12, inside: true)
            .padding(.bottom, 72)
            .allowsHitTesting(false)
        } else if let text = jobs.busy ?? jobs.message {
            HStack(spacing: 9) {
                if jobs.busy != nil { ProgressView().controlSize(.small) }
                Text(text).loud(12.5)
                if jobs.busy == nil && jobs.canUndo { Button("Undo") { model.undo() }.buttonStyle(PillButton()) }
            }
            .padding(.horizontal, 16).frame(minHeight: 38)
            .glass(Capsule(style: .circular), strong: true, lift: 10, inside: true)
            .padding(.bottom, 72)
            .task(id: text) {
                guard jobs.busy == nil else { return }
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if !Task.isCancelled { jobs.message = nil }
            }
        }
    }
}

struct CargoSide: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Cargo").loud(20, .heavy).padding(.leading, 9).padding(.top, 34).padding(.bottom, 8)
            row(.overview)
            head("Your Files")
            ForEach([Room.all, .big, .old, .back, .apps, .kept]) { row($0) }
            head("Claude")
            ForEach([Room.made, .claude]) { row($0) }
            head("New Mac")
            ForEach([Room.pack, .unpack]) { row($0) }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Glide Speed").quiet(11)
                    Spacer()
                    Text("\(Int(model.settings.speed.rounded())) a second").quiet(11)
                }
                HStack(spacing: 7) {
                    Image(systemName: "tortoise.fill").font(.system(size: 10)).foregroundColor(Ink.muted)
                    // Slow speeds get most of the room, because there every step counts.
                    Slider(value: Binding(get: { log(model.settings.speed) }, set: { value in model.change { $0.speed = exp(value).rounded() } }), in: 0...log(Sweep.speeds.upperBound)).controlSize(.mini)
                        .accessibilityLabel("Glide Speed")
                    Image(systemName: "hare.fill").font(.system(size: 10)).foregroundColor(Ink.muted)
                }
                Text("Hold ⌘ and press on a row, or hold ⌘↓. The choice glides on until you let go.").quiet(10.5).fixedSize(horizontal: false, vertical: true)
            }
            .padding(9)
        }
        .padding(9)
        .frame(maxHeight: .infinity)
        .glass(round: 20, inside: true)
    }

    private func head(_ text: String) -> some View { Text(text).quiet(11).padding(.leading, 9).padding(.top, 13).padding(.bottom, 2) }

    private func row(_ room: Room) -> some View {
        let on = model.room == room
        return Button { model.go(room) } label: {
            HStack(spacing: 9) {
                Image(systemName: room.symbol).font(.system(size: 12, weight: .semibold)).frame(width: 18).foregroundColor(on ? Ink.back : theme.hot)
                Text(room.title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(on ? Ink.back : Ink.sand).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(on ? theme.hot : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The name of a page and what it is, with room for buttons.
struct PageHead<Side: View>: View {
    let title: String
    let line: String
    let side: Side

    init(_ title: String, _ line: String, @ViewBuilder side: () -> Side) {
        self.title = title
        self.line = line
        self.side = side()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).loud(22, .bold)
                Text(line).quiet(12)
            }
            Spacer(minLength: 8)
            side
        }
        .padding(.horizontal, 8).padding(.top, 6)
    }
}

// MARK: - Lists

struct ListPage: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(spacing: 10) {
            PageHead(model.room.title, line) {
                if model.room == .all {
                    Button(model.flat ? "Show Folders" : "Every File In Here") { model.toggleFlat() }.buttonStyle(PillButton(on: model.flat))
                }
                TextField("Search", text: $model.search).textFieldStyle(.plain).font(.system(size: 12.5)).foregroundColor(Ink.sand)
                    .padding(.horizontal, 11).frame(width: 170, height: 27).background(Capsule(style: .circular).fill(Ink.veil.opacity(0.09)))
                Button { again() } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(DropButton(size: 27)).accessibilityLabel("Look Again")
            }
            VStack(spacing: 0) {
                if model.room == .all { PathRow().padding(.horizontal, 12).padding(.vertical, 8); rule }
                quick.padding(.horizontal, 12).padding(.vertical, 8)
                rule
                ZStack {
                    // A little room, so the titles do not cover the edge of the glass.
                    RowsTable(model: model).padding(.horizontal, 2).opacity(model.rows.isEmpty ? 0 : 1)
                    if model.rows.isEmpty { empty }
                }
                .frame(maxHeight: .infinity)
                rule
                foot
            }
            .glass(round: 18, inside: true)
        }
    }

    private var rule: some View { Rectangle().fill(Ink.veil.opacity(0.08)).frame(height: 1) }

    private var line: String {
        if model.room == .made, !model.hostName.isEmpty {
            if !model.askedThere { return "Asking \(model.hostName) too." }
            return model.there == nil ? "\(model.hostName) did not answer, so this is only what is on this Mac." : "On this Mac and on \(model.hostName), where your chats run."
        }
        return model.room.line
    }

    private func again() {
        if [.big, .old, .back].contains(model.room) { model.look() }
        if model.room == .made { model.askClaude(again: true) } else { model.load() }
    }

    private var quick: some View {
        HStack(spacing: 7) {
            Text("Choose").quiet(11.5)
            Button("Safe Ones") { model.pick { $0.verdict.isSafe } }.disabled(!model.rows.contains { $0.verdict.isSafe })
            Button("Over 100 MB") { model.pick { $0.size >= 100_000_000 } }
            Button("Older Than A Year") { let year = Date().addingTimeInterval(-365 * 86400); model.pick { $0.date < year && $0.date > .distantPast } }
            Button("All") { model.pick { _ in true } }
            Button("None") { model.pickNone() }.disabled(model.chosenRows.isEmpty)
            Spacer(minLength: 0)
            if model.room == .all { ForEach([Verdict.claude, .important, .remake], id: \.self) { legend($0) } }
        }
        .buttonStyle(PillButton())
    }

    private func legend(_ verdict: Verdict) -> some View {
        HStack(spacing: 5) {
            Circle().fill(Color(nsColor: model.color(verdict))).frame(width: 7, height: 7)
            Text(verdict.title).quiet(11)
        }
        .help(verdict.line)
    }

    @ViewBuilder private var empty: some View {
        let waits = model.loading || ([Room.big, .old, .back].contains(model.room) && model.survey == nil) || (model.room == .made && model.here == nil)
        VStack(spacing: 9) {
            if waits {
                ProgressView()
                Text(model.counted > 0 ? "\(model.counted) files seen" : "Looking").quiet(12.5)
            } else {
                Image(systemName: model.trouble == nil ? model.room.symbol : "lock.fill").font(.system(size: 34, weight: .semibold)).foregroundColor(theme.hot)
                Text(model.trouble == nil ? (model.search.isEmpty ? "Nothing Here" : "Nothing Found") : "This Folder Does Not Open").loud(16, .bold)
                if let trouble = model.trouble {
                    Text(trouble).quiet(12).multilineTextAlignment(.center)
                    Button("Allow In System Settings") { CargoModel.fullAccess() }.buttonStyle(PillButton())
                } else if model.room == .kept {
                    Text("Choose something in a list and press Keep.").quiet(12)
                }
            }
        }
        .padding(30).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var foot: some View {
        let picked = model.picked, near = picked.filter { !$0.far }
        return HStack(spacing: 9) {
            if picked.isEmpty {
                Text(model.flat && model.room == .all && model.flatCount > model.rows.count ? "The \(model.rows.count) biggest of \(model.flatCount) files" : "\(model.rows.count) items").quiet(12)
            } else {
                Text("\(picked.count) chosen, \(FileItem.size(model.pickedSize))").loud(12.5)
                if picked.count == 1 { Text(model.place(of: picked[0])).quiet(11.5).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
            }
            Spacer(minLength: 6)
            Button("Show In Finder") { model.showInFinder() }.buttonStyle(PillButton()).disabled(near.isEmpty)
            Button { model.toggleKeep() } label: { Label("Keep", systemImage: "star.fill") }.buttonStyle(PillButton()).disabled(near.isEmpty)
            Button { model.askTrash() } label: { Label("Move To Trash", systemImage: "trash.fill") }.buttonStyle(PillButton(on: !near.isEmpty)).disabled(near.isEmpty)
        }
        .padding(.horizontal, 12).frame(height: 44)
    }
}

struct PathRow: View {
    @EnvironmentObject var model: CargoModel

    private var parts: [(String, URL)] {
        var list: [(String, URL)] = []
        var at = model.folder
        while at.path != "/" && list.count < 40 {
            if at.path == model.home.path { return ([("Home", at)] + list.reversed()) }
            list.append((at.lastPathComponent, at))
            at = at.deletingLastPathComponent()
        }
        return [("Mac", URL(fileURLWithPath: "/"))] + list.reversed()
    }

    var body: some View {
        HStack(spacing: 6) {
            Button { model.up() } label: { Image(systemName: "chevron.up") }.buttonStyle(DropButton(size: 24)).disabled(model.folder.path == "/").accessibilityLabel("Up")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    let list = parts
                    ForEach(Array(list.enumerated()), id: \.offset) { i, part in
                        if i > 0 { Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundColor(Ink.muted) }
                        Button(part.0) { model.enter(part.1) }
                            .buttonStyle(.plain).font(.system(size: 12.5, weight: i == list.count - 1 ? .bold : .medium))
                            .foregroundColor(i == list.count - 1 ? Ink.sand : Ink.muted).padding(.horizontal, 4).padding(.vertical, 3)
                    }
                }
            }
            Text(model.atlas.about(model.folder.path, isFolder: true).line).quiet(11.5).lineLimit(1)
        }
    }
}

/// What goes to the Trash, before it goes.
struct ReviewCard: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared
    let list: [Thing]

    var body: some View {
        let size = list.reduce(Int64(0)) { $0 + max(0, $1.size) }
        let careful = list.filter { $0.verdict == .important || $0.verdict == .claude }
        let loose = list.filter { model.isLoose($0) }
        let shared = list.count <= 3000 ? list.filter { CargoModel.isShared($0.url) } : []
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea().onTapGesture { model.review = nil }
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(list.count == 1 ? "Move \(list[0].name) To The Trash?" : "Move \(list.count) Things To The Trash?").loud(20, .bold).lineLimit(2)
                    Text("\(FileItem.size(size)). They stay in the Trash until you empty it, and ⌘Z brings them back.").quiet(12)
                }
                HStack(spacing: 8) {
                    ForEach(Verdict.allCases, id: \.self) { verdict in
                        let count = list.filter { $0.verdict == verdict }.count
                        if count > 0 {
                            HStack(spacing: 6) {
                                Circle().fill(Color(nsColor: model.color(verdict))).frame(width: 8, height: 8)
                                Text(verdict.title).loud(12)
                                Text("\(count)").quiet(12)
                            }
                            .padding(.horizontal, 10).frame(height: 26).background(Capsule(style: .circular).fill(Ink.veil.opacity(0.08)))
                        }
                    }
                }
                if !careful.isEmpty { warning("Look twice at " + names(careful) + ".") }
                if !loose.isEmpty { warning("Not in your pack yet: " + names(loose) + ".") }
                if !shared.isEmpty { warning("In iCloud or another cloud, so also gone on your other devices: " + names(shared) + ".") }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(list.prefix(400)) { thing in
                            HStack(spacing: 8) {
                                Circle().fill(Color(nsColor: model.color(thing.verdict))).frame(width: 6, height: 6)
                                Text(thing.name).loud(12, .medium).lineLimit(1)
                                Text(thing.line).quiet(11).lineLimit(1)
                                Spacer(minLength: 6)
                                Text(thing.size < 0 ? "" : FileItem.size(thing.size)).quiet(11)
                            }
                            .frame(height: 24)
                        }
                        if list.count > 400 { Text("And \(list.count - 400) more").quiet(11.5).frame(height: 24) }
                    }
                    .padding(.horizontal, 10)
                }
                .frame(maxHeight: 220)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.2)))
                HStack {
                    Spacer()
                    Button("Cancel") { model.review = nil }.buttonStyle(PillButton()).keyboardShortcut(.cancelAction)
                    Button("Move To Trash") { model.trash() }.buttonStyle(PillButton(on: true)).keyboardShortcut(.defaultAction)
                }
            }
            .padding(22).frame(width: 560)
            .glass(round: 26, strong: true, lift: 30, inside: true)
        }
        .transition(.opacity)
    }

    private func names(_ list: [Thing]) -> String { list.prefix(3).map { $0.name }.joined(separator: ", ") + (list.count > 3 ? " and \(list.count - 3) more" : "") }

    private func warning(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12)).foregroundColor(theme.hot)
            Text(text).loud(12, .medium).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Overview

struct OverviewPage: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PageHead("Overview", "What is on this Mac, and what is ready to move.") {
                    Button { model.look() } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(DropButton(size: 27)).accessibilityLabel("Look Again")
                }
                space
                HStack(alignment: .top, spacing: 12) {
                    tile(.back, model.survey.map { FileItem.size($0.back.reduce(0) { $0 + $1.size }) })
                    tile(.old, model.survey.map { FileItem.size($0.old.reduce(0) { $0 + $1.size }) })
                    tile(.big, model.survey.map { "\($0.big.count)" })
                    tile(.made, model.here.map { "\($0.projects.count + (model.there?.projects.count ?? 0))" })
                }
                move
                if let shut = model.survey?.closed, !shut.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.fill").foregroundColor(theme.warm)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(shut.count == 1 ? "1 Folder Is Closed" : "\(shut.count) Folders Are Closed").loud(13)
                            Text("macOS keeps things like Mail, Photos and iCloud Drive shut. With Full Disk Access Cargo can count them too. It still never sends anything anywhere.").quiet(11.5).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button("Allow") { CargoModel.fullAccess() }.buttonStyle(PillButton())
                    }
                    .padding(16).glass(round: 18, inside: true)
                }
            }
            .padding(.bottom, 20)
        }
        .onAppear { model.askClaude() }
    }

    private var space: some View {
        let totals = model.survey?.totals ?? [:]
        let sum = max(1, totals.values.reduce(0, +))
        let list = Verdict.allCases.compactMap { verdict in totals[verdict].map { (verdict, $0) } }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        return VStack(alignment: .leading, spacing: 13) {
            if model.survey == nil {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(model.counted > 0 ? "\(model.counted) files seen" : "Looking at your files").loud(13)
                }
                .frame(height: 92)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(FileItem.size(sum)).loud(30, .heavy)
                    Text("in \(model.survey?.files ?? 0) files").quiet(13)
                }
                DotField(parts: list.map { (Color(nsColor: model.color($0.0)), Double($0.1) / Double(sum)) }).frame(height: 62)
                HStack(spacing: 16) {
                    ForEach(list, id: \.0) { verdict, size in
                        HStack(spacing: 6) {
                            Circle().fill(Color(nsColor: model.color(verdict))).frame(width: 8, height: 8)
                            Text(verdict.title).loud(12)
                            Text(FileItem.size(size)).quiet(12)
                        }
                        .help(verdict.line)
                    }
                }
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .glass(round: 20, inside: true)
    }

    private func tile(_ room: Room, _ value: String?) -> some View {
        Button { model.go(room) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: room.symbol).font(.system(size: 15, weight: .semibold)).foregroundColor(theme.hot).frame(height: 18)
                Text(value ?? "–").loud(21, .bold)
                Text(room.title).quiet(11.5)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .glass(round: 18, inside: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var move: some View {
        let pack = model.notes.packs.last
        return VStack(alignment: .leading, spacing: 11) {
            Text("To A New Mac Without Losing Anything").loud(15, .bold)
            step(1, "Mark what matters", "Choose it in any list and press Keep.", !model.notes.kept.isEmpty, .all)
            step(2, "Pack", pack.map { "Packed on \(CargoModel.day.string(from: $0.date)), \(FileItem.size($0.bytes)). Every byte was read back and compared." } ?? "Claude's things, what you marked and your folders go on a disk. Every byte is read back and compared.", pack != nil, .pack)
            step(3, "Unpack on the new Mac", "Claude's apps come as Apple chip versions there, and your chats go on where they stopped.", false, .unpack)
            step(4, "Look at it there, then clean up here", "First open a few things on the new Mac. Only then empty this one.", false, .back)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .glass(round: 20, inside: true)
    }

    private func step(_ number: Int, _ title: String, _ line: String, _ done: Bool, _ room: Room) -> some View {
        Button { model.go(room) } label: {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(done ? theme.hot : Ink.veil.opacity(0.09)).frame(width: 25, height: 25)
                    if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundColor(Ink.back) } else { Text("\(number)").loud(12, .bold) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).loud(13)
                    Text(line).quiet(11.5).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Your disk as a field of dots, every color as big as its share.
struct DotField: View {
    let parts: [(Color, Double)]

    var body: some View {
        Canvas { context, size in
            let gap: CGFloat = 10.5
            let down = max(1, Int(size.height / gap)), across = max(1, Int(size.width / gap)), all = down * across
            var at = 0, sum = 0.0
            for (color, share) in parts {
                sum += share
                let end = min(all, max(at + 1, Int((sum * Double(all)).rounded())))
                while at < end {
                    let x = CGFloat(at / down) * gap + gap / 2, y = CGFloat(at % down) * gap + gap / 2
                    context.fill(Path(ellipseIn: CGRect(x: x - 3.4, y: y - 3.4, width: 6.8, height: 6.8)), with: .color(color))
                    at += 1
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Pack

struct WorkCard: View {
    @EnvironmentObject var model: CargoModel
    let work: Work

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                DotRing(value: max(0, work.part), count: 40, dot: 5).frame(width: 132, height: 132)
                Text("\(Int(max(0, work.part) * 100))%").loud(24, .heavy)
            }
            Text(work.title).loud(16, .bold)
            Text(work.line).quiet(12)
            Button("Stop") { model.stopWork() }.buttonStyle(PillButton())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glass(round: 20, inside: true)
    }
}

struct PackPage: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(spacing: 10) {
            PageHead("Pack", "For a disk or a folder. Nothing on this Mac changes.") { EmptyView() }
            if let work = model.work {
                WorkCard(work: work)
            } else if let packed = model.packed {
                done(packed.folder, packed.manifest, packed.trouble)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Crate.Group.allCases, id: \.self) { group in
                            let list = model.wishes.filter { $0.group == group }
                            if !list.isEmpty { section(group, list) }
                        }
                        Toggle(isOn: $model.keys) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Also Take Keys And Passwords").loud(12.5)
                                Text("Files such as .env in Claude's projects. Without this Cargo leaves them out and tells you which.").quiet(11.5)
                            }
                        }
                        .toggleStyle(.switch).controlSize(.small).padding(.horizontal, 16).padding(.bottom, 6)
                    }
                }
                foot
            }
        }
    }

    private func section(_ group: Crate.Group, _ list: [Wish]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(group.title).loud(13.5, .bold).padding(.bottom, 4)
            ForEach(list) { wish in
                HStack(spacing: 11) {
                    Toggle(wish.title, isOn: Binding(get: { wish.on }, set: { on in if let i = model.wishes.firstIndex(where: { $0.id == wish.id }) { model.wishes[i].on = on } }))
                        .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(wish.title).loud(12.5).lineLimit(1)
                        Text(wish.line).quiet(11).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if let chips = wish.crate.chips, !chips.isEmpty, !chips.contains("arm64") {
                        Text(wish.crate.project == nil ? "Intel" : "New Version There").font(.system(size: 10, weight: .bold)).foregroundColor(theme.warm)
                    }
                    Text(wish.bytes < 0 ? "Counting" : FileItem.size(wish.bytes)).font(.system(size: 12).monospacedDigit()).foregroundColor(Ink.muted)
                }
                .padding(.vertical, 4).opacity(wish.on ? 1 : 0.6)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .glass(round: 18, inside: true)
    }

    private var foot: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(FileItem.size(model.planSize)).loud(16, .bold)
                Text(model.target.map { "To \($0.lastPathComponent)" } ?? "Choose where it goes").quiet(11.5)
            }
            Spacer()
            ForEach(CargoModel.disks(), id: \.self) { disk in
                Button { model.target = disk } label: { Label(FileManager.default.displayName(atPath: disk.path), systemImage: "externaldrive.fill") }.buttonStyle(PillButton(on: model.target == disk))
            }
            Button(model.target == nil && CargoModel.disks().isEmpty ? "Choose A Folder" : "Other Folder") { model.chooseTarget() }.buttonStyle(PillButton(on: model.target == nil && CargoModel.disks().isEmpty))
            Button("Pack Now") { model.pack() }.buttonStyle(PillButton(on: model.target != nil)).disabled(model.target == nil || !model.wishes.contains { $0.on })
        }
        .padding(.horizontal, 16).frame(height: 56).glass(round: 18, inside: true)
    }

    private func done(_ folder: URL, _ manifest: Manifest, _ trouble: [String]) -> some View {
        VStack(spacing: 12) {
            Image(systemName: trouble.isEmpty ? "checkmark.seal.fill" : "exclamationmark.triangle.fill").font(.system(size: 42)).foregroundColor(theme.hot)
            Text(trouble.isEmpty ? "Packed And Checked" : "Packed, But Not Everything").loud(20, .bold)
            Text("\(manifest.crates.count) things, \(FileItem.size(manifest.crates.reduce(0) { $0 + $1.bytes })). Every byte was read back from the disk and compared.").quiet(12.5)
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(trouble, id: \.self) { text in Label(text, systemImage: "xmark.circle.fill").font(.system(size: 12)).foregroundColor(theme.hot) }
                    ForEach(manifest.crates) { crate in
                        VStack(alignment: .leading, spacing: 1) {
                            Label("\(crate.title), \(FileItem.size(crate.bytes))", systemImage: "checkmark").font(.system(size: 12)).foregroundColor(Ink.sand)
                            if let note = crate.note { Text(note).quiet(11).padding(.leading, 22).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                    let left = model.wishes.filter { !$0.on }.map { $0.title }
                    if !left.isEmpty { Text("Not in the pack, because you left it off: \(left.joined(separator: ", ")).").quiet(11.5).padding(.top, 8).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            }
            .frame(maxWidth: 560)
            HStack {
                Button("Show In Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }.buttonStyle(PillButton())
                Button("Pack Again") { model.packAgain() }.buttonStyle(PillButton())
            }
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
        .glass(round: 20, inside: true)
    }
}

// MARK: - Unpack

struct UnpackPage: View {
    @EnvironmentObject var model: CargoModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(spacing: 10) {
            PageHead("Unpack", "Nothing on this Mac is replaced. Two different files with one name both stay.") {
                Button("Open A Pack") { model.choosePack() }.buttonStyle(PillButton()).disabled(model.work != nil)
            }
            if let work = model.work {
                WorkCard(work: work)
            } else if let (_, manifest) = model.found {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        about(manifest)
                        ForEach(Crate.Group.allCases, id: \.self) { group in
                            let list = manifest.crates.filter { $0.group == group }
                            if !list.isEmpty { section(group, list, manifest) }
                        }
                        if !manifest.apps.isEmpty {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Install These Again").loud(13.5, .bold)
                                Text("Then you get the newest version, made for this chip.").quiet(11.5)
                                Text(manifest.apps.joined(separator: "   ·   ")).loud(12, .medium).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(16).frame(maxWidth: .infinity, alignment: .leading).glass(round: 18, inside: true)
                        }
                    }
                }
                HStack {
                    Text("Only open a pack that you made yourself.").quiet(11.5)
                    Spacer()
                    Button("Bring It Home") { model.unpack() }.buttonStyle(PillButton(on: true)).disabled(manifest.crates.allSatisfy { model.landed[$0.id] != nil || model.leave.contains($0.id) })
                }
                .padding(.horizontal, 16).frame(height: 50).glass(round: 18, inside: true)
            } else {
                VStack(spacing: 9) {
                    Image(systemName: Room.unpack.symbol).font(.system(size: 40, weight: .semibold)).foregroundColor(theme.hot)
                    Text("Connect The Disk With Your Pack").loud(17, .bold)
                    Text("Cargo sees it by itself. You can also open the folder.").quiet(12.5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).glass(round: 20, inside: true)
            }
        }
    }

    private func about(_ manifest: Manifest) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "shippingbox.fill").font(.system(size: 26)).foregroundColor(theme.hot)
            VStack(alignment: .leading, spacing: 2) {
                Text("Packed On \(CargoModel.day.string(from: manifest.made))").loud(15, .bold)
                Text("From a Mac with \(manifest.chip == "arm64" ? "an Apple chip" : "an Intel chip"). This Mac has \(Chip.isApple ? "an Apple chip" : "an Intel chip").").quiet(12)
            }
            Spacer()
        }
        .padding(16).glass(round: 18, inside: true)
    }

    private func section(_ group: Crate.Group, _ list: [Crate], _ manifest: Manifest) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(group.title).loud(13.5, .bold).padding(.bottom, 4)
            ForEach(list) { crate in row(crate, manifest) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .glass(round: 18, inside: true)
    }

    private func row(_ crate: Crate, _ manifest: Manifest) -> some View {
        let landing = model.landed[crate.id], maker = CargoModel.canMakeAgain(crate, manifest, chip: Chip.name)
        return HStack(spacing: 11) {
            if landing != nil {
                Image(systemName: "checkmark.circle.fill").foregroundColor(theme.hot).frame(width: 26)
            } else if maker != nil {
                Image(systemName: "hammer.fill").foregroundColor(theme.warm).frame(width: 26)
            } else {
                Toggle(crate.title, isOn: Binding(get: { !model.leave.contains(crate.id) }, set: { on in if on { model.leave.remove(crate.id) } else { model.leave.insert(crate.id) } }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(crate.title).loud(12.5).lineLimit(1)
                Text(line(crate, landing, maker)).quiet(11).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if landing != nil, crate.make != nil, manifest.chip != Chip.name {
                Button("Make It Again") { model.makeAgain(crate) }.buttonStyle(PillButton(on: true)).help("Opens Terminal and shows what it will do first.")
                Button("Ask Claude") { model.copyQuestion(crate) }.buttonStyle(PillButton()).help("Copies a question that you can paste in Claude.")
            } else {
                Text(FileItem.size(crate.bytes)).font(.system(size: 12).monospacedDigit()).foregroundColor(Ink.muted)
            }
        }
        .padding(.vertical, 4)
    }

    private func line(_ crate: Crate, _ landing: Landing?, _ maker: Crate?) -> String {
        if let text = model.failed[crate.id] { return text }
        if let landing = landing {
            var words = ["\(landing.new) new"]
            if landing.same > 0 { words.append("\(landing.same) were here already") }
            if landing.beside > 0 { words.append("\(landing.beside) kept next to a different one") }
            if !landing.trouble.isEmpty { words.append("not copied: " + landing.trouble.prefix(2).joined(separator: "; ")) }
            return words.joined(separator: ", ")
        }
        if let maker = maker { return "The old one is for Intel. \(maker.title) makes a new one for this chip." }
        if !crate.fits(Chip.name) { return "Made for the other chip. " + (Chip.isApple ? "macOS runs it through Rosetta." : "It does not run on this Mac.") }
        return crate.note ?? crate.place.replacingOccurrences(of: "~/", with: "Home/")
    }
}
