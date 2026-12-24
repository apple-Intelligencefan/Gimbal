import Foundation

/// The rules for new names, apart from the screen so they can be tested.
struct NamePlan: Equatable {
    enum Letters: String, CaseIterable, Identifiable {
        case same = "As They Are", lower = "Small", upper = "Capitals", title = "First Letters"
        var id: String { rawValue }
    }

    var find = ""
    var replace = ""
    var before = ""
    var after = ""
    var number = false
    var from = 1
    var letters = Letters.same

    func names(_ old: [String]) -> [String] {
        let digits = max(2, String(from + old.count - 1).count)
        return old.enumerated().map { i, name in
            let ext = (name as NSString).pathExtension
            // A name that starts with a dot has no extension.
            let whole = ext.isEmpty || (name as NSString).deletingPathExtension.isEmpty
            var base = whole ? name : (name as NSString).deletingPathExtension
            if !find.isEmpty { base = base.replacingOccurrences(of: find, with: replace, options: .caseInsensitive) }
            switch letters {
            case .same: break
            case .lower: base = base.lowercased()
            case .upper: base = base.uppercased()
            case .title: base = base.capitalized
            }
            base = before + base + after
            if number {
                let text = String(from + i)
                base += " " + String(repeating: "0", count: max(0, digits - text.count)) + text
            }
            return whole ? base : base + "." + ext
        }
    }
}

/// Divides a rectangle in pieces, each as large as its share.
enum Tiles {
    static func lay(_ sizes: [Double], in box: CGRect) -> [CGRect] {
        guard !sizes.isEmpty else { return [] }
        if sizes.count == 1 { return [box] }
        let total = sizes.reduce(0, +)
        guard total > 0 else { return sizes.map { _ in .zero } }
        // Cut where both halves weigh about the same.
        var first = 0.0
        var cut = 0
        repeat {
            first += sizes[cut]
            cut += 1
        } while cut < sizes.count - 1 && first + sizes[cut] / 2 < total / 2
        let share = CGFloat(first / total)
        let a: CGRect, b: CGRect
        if box.width >= box.height {
            a = CGRect(x: box.minX, y: box.minY, width: box.width * share, height: box.height)
            b = CGRect(x: a.maxX, y: box.minY, width: box.width - a.width, height: box.height)
        } else {
            a = CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * share)
            b = CGRect(x: box.minX, y: a.maxY, width: box.width, height: box.height - a.height)
        }
        return lay(Array(sizes[..<cut]), in: a) + lay(Array(sizes[cut...]), in: b)
    }
}
