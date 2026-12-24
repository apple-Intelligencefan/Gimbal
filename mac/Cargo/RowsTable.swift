import AppKit
import SwiftUI

/// The list. It is Apple's own table, because that stays quick with thousands of rows, with Gimbal's glide on top.
struct RowsTable: NSViewRepresentable {
    @ObservedObject var model: CargoModel
    @ObservedObject var theme = Theme.shared

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeNSView(context: Context) -> NSScrollView {
        let table = SweepTable()
        table.style = .fullWidth
        table.backgroundColor = .clear
        table.rowHeight = 34
        table.intercellSpacing = NSSize(width: 8, height: 0)
        table.allowsMultipleSelection = true
        table.allowsColumnReordering = false
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.gridStyleMask = []
        for (id, title, width, least) in [("name", "Name", 250.0, 150.0), ("line", "What It Is For", 330, 160), ("size", "Size", 78, 64), ("date", "Changed", 96, 84)] {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
            column.title = title
            column.width = width
            column.minWidth = least
            column.sortDescriptorPrototype = NSSortDescriptor(key: id, ascending: id == "name" || id == "line")
            table.addTableColumn(column)
        }
        table.dataSource = context.coordinator
        table.delegate = context.coordinator
        table.target = context.coordinator
        table.doubleAction = #selector(Coordinator.open)
        table.menu = context.coordinator.makeMenu()
        table.setAccessibilityLabel("Files")
        context.coordinator.table = table
        context.coordinator.connect()
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.scrollerStyle = .overlay
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) { context.coordinator.adopt() }

    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
        let model: CargoModel
        weak var table: SweepTable?
        private var stamp = -1
        private var telling = false
        private var tint = NSColor.clear

        init(_ model: CargoModel) { self.model = model }

        func connect() {
            guard let table = table else { return }
            table.speed = { [weak model] in model?.settings.speed ?? 8 }
            table.mayPick = { [weak model] row in model.map { row < $0.rows.count && $0.mayPick($0.rows[row]) } ?? false }
            table.news = { [weak model] on in model?.sweeping = on }
        }

        /// Brings the list and the choice in line with the model.
        func adopt() {
            guard let table = table else { return }
            let hot = NSColor(Theme.shared.hot)
            if stamp != model.stamp {
                stamp = model.stamp
                table.stop()
                telling = true
                table.reloadData()
                telling = false
            } else if tint != hot {
                table.enumerateAvailableRowViews { view, _ in view.needsDisplay = true }
            }
            tint = hot
            let wanted = model.chosenRows
            if !table.isSweeping && table.selectedRowIndexes != wanted {
                telling = true
                table.selectRowIndexes(wanted, byExtendingSelection: false)
                telling = false
            }
        }

        func numberOfRows(in tableView: NSTableView) -> Int { model.rows.count }

        func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? { GlowRow() }

        func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
            guard let column = column, row < model.rows.count else { return nil }
            let thing = model.rows[row]
            let cell = tableView.makeView(withIdentifier: column.identifier, owner: nil) as? RowCell ?? RowCell(column.identifier)
            switch column.identifier.rawValue {
            case "name": cell.show(thing.name, image: model.icon(thing), chip: model.chip(thing), color: Palette.sand, weight: .medium)
            case "line": cell.show(thing.line, dot: model.color(thing.verdict), color: Palette.muted)
            case "size": cell.show(thing.size < 0 ? "" : FileItem.size(thing.size), color: Palette.muted, right: true)
            default: cell.show(thing.date == .distantPast ? "" : CargoModel.day.string(from: thing.date), color: Palette.muted)
            }
            cell.toolTip = column.identifier.rawValue == "line" ? "\(thing.verdict.title): \(thing.verdict.line)\n\(thing.line)" : model.place(of: thing)
            return cell
        }

        func tableView(_ tableView: NSTableView, selectionIndexesForProposedSelection rows: IndexSet) -> IndexSet { rows }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !telling, let table = table else { return }
            model.choose(table.selectedRowIndexes)
        }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
            guard let first = tableView.sortDescriptors.first, let key = first.key else { return }
            model.sort(by: key, up: first.ascending)
        }

        func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
            row < model.rows.count && !model.rows[row].far ? model.rows[row].url as NSURL : nil
        }

        @objc func open() {
            guard let table = table, table.clickedRow >= 0, table.clickedRow < model.rows.count else { return }
            model.open(model.rows[table.clickedRow])
        }

        // MARK: The menu

        func makeMenu() -> NSMenu {
            let menu = NSMenu()
            menu.delegate = self
            return menu
        }

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let table = table, table.clickedRow >= 0, table.clickedRow < model.rows.count else { return }
            // A click outside of the choice is about that one row.
            if !table.selectedRowIndexes.contains(table.clickedRow) { table.selectRowIndexes([table.clickedRow], byExtendingSelection: false) }
            func add(_ title: String, _ action: Selector) {
                let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
                item.target = self
                menu.addItem(item)
            }
            let far = model.rows[table.clickedRow].far
            if !far {
                add("Open", #selector(open))
                add("Show In Finder", #selector(show))
            }
            add("Copy Path", #selector(path))
            menu.addItem(.separator())
            add("Select Same Kind", #selector(same))
            if !far {
                add("Keep", #selector(keep))
                menu.addItem(.separator())
                add("Move To Trash", #selector(trash))
            }
        }

        @objc private func show() { model.showInFinder() }
        @objc private func path() { model.copyPaths() }
        @objc private func same() { if let row = table?.clickedRow, row >= 0 { model.pickSame(as: model.rows[row]) } }
        @objc private func keep() { model.toggleKeep() }
        @objc private func trash() { model.askTrash() }
    }
}

/// Text, with a picture or a dot in front and a small word behind it.
final class RowCell: NSTableCellView {
    private let label = NSTextField(labelWithString: "")
    private let picture = NSImageView()
    private let word = NSTextField(labelWithString: "")
    private let dot = NSView()
    private var stack = NSStackView()

    init(_ id: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        identifier = id
        label.lineBreakMode = id.rawValue == "name" ? .byTruncatingMiddle : .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.cell?.usesSingleLineMode = true
        word.font = .systemFont(ofSize: 9.5, weight: .bold)
        word.setContentCompressionResistancePriority(.required, for: .horizontal)
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 3.5
        stack = NSStackView(views: [picture, dot, label, word])
        stack.spacing = 7
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            picture.widthAnchor.constraint(equalToConstant: 20), picture.heightAnchor.constraint(equalToConstant: 20),
            dot.widthAnchor.constraint(equalToConstant: 7), dot.heightAnchor.constraint(equalToConstant: 7),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2), stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    func show(_ text: String, image: NSImage? = nil, dot color: NSColor? = nil, chip: String = "", color ink: NSColor, weight: NSFont.Weight = .regular, right: Bool = false) {
        label.stringValue = text
        label.textColor = ink
        label.font = right ? .monospacedDigitSystemFont(ofSize: 12, weight: weight) : .systemFont(ofSize: 12.5, weight: weight)
        label.alignment = right ? .right : .left
        picture.image = image
        picture.isHidden = image == nil
        dot.isHidden = color == nil
        dot.layer?.backgroundColor = color?.cgColor
        word.stringValue = chip
        word.isHidden = chip.isEmpty
        word.textColor = NSColor(Theme.shared.warm)
    }
}

/// A chosen row glows in the color of Gimbal.
final class GlowRow: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        let hot = NSColor(Theme.shared.hot)
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 1.5), xRadius: 9, yRadius: 9)
        hot.withAlphaComponent(0.24).setFill()
        shape.fill()
        hot.withAlphaComponent(0.55).setStroke()
        shape.lineWidth = 1
        shape.stroke()
    }

    override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }
}

/// Hold ⌘ and the mouse, or ⌘ and an arrow, and the choice glides on slowly until you let go.
final class SweepTable: NSTableView {
    var speed: () -> Double = { 8 }
    var mayPick: (Int) -> Bool = { _ in true }
    var news: (Bool) -> Void = { _ in }
    private enum Hold { case mouse(at: NSPoint), key(UInt16, Double) }
    private var hold: Hold?
    private var sweep: Sweep?
    private var row = -1
    private var began = Date()
    private var last = Date()
    private var hand = NSPoint.zero
    private var shown = -1
    private var timer: Timer?
    var isSweeping: Bool { sweep != nil }

    private static let pause = 0.24

    override func mouseDown(with event: NSEvent) {
        let spot = convert(event.locationInWindow, from: nil)
        let row = self.row(at: spot)
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard flags == .command, row >= 0, event.clickCount == 1 else {
            super.mouseDown(with: event)
            return
        }
        window?.makeFirstResponder(self)
        start(.mouse(at: event.locationInWindow), row)
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard event.keyCode == 125 || event.keyCode == 126, flags == .command, numberOfRows > 0 else {
            super.keyDown(with: event)
            return
        }
        // Holding a key repeats it. The glide runs on its own clock.
        guard !event.isARepeat, hold == nil else { return }
        let down = event.keyCode == 125
        let from = down ? (selectedRowIndexes.last ?? rows(in: visibleRect).location) : (selectedRowIndexes.first ?? rows(in: visibleRect).location)
        start(.key(event.keyCode, down ? 1 : -1), min(numberOfRows - 1, max(0, from)))
    }

    private func start(_ hold: Hold, _ row: Int) {
        self.hold = hold
        self.row = row
        began = Date()
        last = began
        hand = NSEvent.mouseLocation
        timer?.invalidate()
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Letting go before the glide starts is a normal click or one step.
    func stop() {
        guard let hold = hold else { return }
        let glided = sweep != nil
        timer?.invalidate()
        timer = nil
        self.hold = nil
        sweep = nil
        shown = -1
        if glided {
            news(false)
            return
        }
        guard row < numberOfRows else { return }
        var rows = selectedRowIndexes
        switch hold {
        case .mouse: if rows.contains(row) { rows.remove(row) } else if mayPick(row) { rows.insert(row) }
        case .key(_, let way):
            let next = min(numberOfRows - 1, max(0, rows.isEmpty ? row : row + Int(way)))
            if mayPick(next) { rows.insert(next) }
            scrollRowToVisible(next)
        }
        selectRowIndexes(rows, byExtendingSelection: false)
    }

    /// Asks the keyboard and the mouse themselves: macOS does not tell when a key goes up while ⌘ is down.
    private var isHeld: Bool {
        guard let hold = hold, window?.isKeyWindow == true, NSEvent.modifierFlags.contains(.command) else { return false }
        switch hold {
        case .mouse: return NSEvent.pressedMouseButtons & 1 != 0
        case .key(let code, _): return CGEventSource.keyState(.combinedSessionState, key: code)
        }
    }

    private func tick() {
        guard let hold = hold, isHeld, numberOfRows > 0 else {
            stop()
            return
        }
        let now = Date()
        let time = min(0.1, now.timeIntervalSince(last))
        last = now
        let mouse = NSEvent.mouseLocation
        let moved = hypot(mouse.x - hand.x, mouse.y - hand.y) > 3
        if sweep == nil {
            guard now.timeIntervalSince(began) > SweepTable.pause || (moved && isMouse) else { return }
            var byKey: Bool?
            if case .key = hold { byKey = true }
            sweep = Sweep(start: row, count: numberOfRows, before: selectedRowIndexes, adds: byKey)
            news(true)
        }
        var way = 1.0, boost = 1.0
        if case .key(_, let up) = hold { way = up }
        if case .mouse(let start) = hold, let window = window {
            let here = window.mouseLocationOutsideOfEventStream
            // Up on the screen is a higher number.
            let pulled = Double(start.y - here.y)
            if pulled < -40 { way = -1 }
            boost = Sweep.boost(pulled)
            if moved {
                hand = mouse
                let under = self.row(at: convert(here, from: nil))
                if under >= 0, way > 0 ? under > sweep!.row : under < sweep!.row { sweep!.reach(under) }
            }
        }
        sweep!.move(way * boost * speed() * time)
        follow(sweep!.head, down: way > 0)
        let at = sweep!.row
        guard at != shown else { return }
        shown = at
        // One tick for a row, and never more than twenty in a second.
        Haptic.tap(.tick, gap: 0.05)
        selectRowIndexes(sweep!.rows(mayPick), byExtendingSelection: false)
    }

    private var isMouse: Bool { if case .mouse = hold { return true } else { return false } }

    /// Scrolls like a page, a little at a time, so the last row stays in view.
    private func follow(_ head: Double, down: Bool) {
        guard let clip = enclosingScrollView?.contentView else { return }
        let tall = rowHeight + intercellSpacing.height
        let y = CGFloat(head) * tall
        let seen = clip.bounds
        var next = seen.origin.y
        if down { next = max(next, y - seen.height * 0.68) } else { next = min(next, y - seen.height * 0.32) }
        next = clip.constrainBoundsRect(NSRect(x: seen.origin.x, y: next, width: seen.width, height: seen.height)).origin.y
        guard abs(next - seen.origin.y) > 0.1 else { return }
        clip.setBoundsOrigin(NSPoint(x: seen.origin.x, y: next))
        enclosingScrollView?.reflectScrolledClipView(clip)
    }
}
