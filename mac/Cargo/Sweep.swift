import Foundation

/// Hold ⌘ and the selection glides on by itself, like a page that scrolls slowly. This is only the counting.
struct Sweep {
    static let speeds: ClosedRange<Double> = 1...80
    let start: Int
    let count: Int
    let before: IndexSet
    /// Starting on a row that was already chosen takes rows away instead.
    let adds: Bool
    private(set) var head: Double

    init(start: Int, count: Int, before: IndexSet, adds: Bool? = nil) {
        self.start = start
        self.count = count
        self.before = before
        self.adds = adds ?? !before.contains(start)
        head = Double(start)
    }

    var row: Int { min(count - 1, max(0, Int(head.rounded()))) }
    var isAtEnd: Bool { row == count - 1 }

    /// Rows can be parts of a row, so slow is really slow.
    mutating func move(_ rows: Double) { head = min(Double(count - 1), max(0, head + rows)) }

    /// The hand is already further than the glide.
    mutating func reach(_ row: Int) { head = Double(min(count - 1, max(0, row))) }

    /// Going back gives rows back.
    func rows(_ mayPick: (Int) -> Bool) -> IndexSet {
        let passed = IndexSet(integersIn: min(start, row)...max(start, row))
        return adds ? before.union(passed.filteredIndexSet(includeInteger: mayPick)) : before.subtracting(passed)
    }

    /// Pulling further away from where you pressed goes faster, up to four times.
    static func boost(_ distance: Double) -> Double { 1 + min(3, max(0, abs(distance) - 60) / 60) }

    /// One step on the slider. Steps grow, because 2 to 3 is a big change and 50 to 51 is none.
    static func step(_ speed: Double, faster: Bool) -> Double {
        min(speeds.upperBound, max(speeds.lowerBound, (speed * (faster ? 1.35 : 1 / 1.35)).rounded(.toNearestOrAwayFromZero) + (faster && speed < 3 ? 1 : 0)))
    }
}
