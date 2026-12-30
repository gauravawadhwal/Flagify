import SwiftUI

/// Which country is where on a map, as a grid of small squares. It says what lies under a name
/// thousands of times faster than the outlines could.
struct LandGrid {
    /// The side of a square, in map units: less than a point on screen with the whole map in view.
    static let cell: CGFloat = 20
    /// How far the grid goes beyond the countries' own map, because the landmarks' map does too.
    static let margin: CGFloat = 2_400

    /// The countries in the grid, by their number in `squares`, which starts at 1.
    let codes: [String]
    private let columns: Int
    private let rows: Int
    private var squares: [UInt8]

    static let sea: UInt8 = 0
    /// Land that isn't part of this continent's game.
    static let otherLand: UInt8 = 255

    init(size: CGSize, land: [Path], countries: [(code: String, path: Path)]) {
        columns = Int((size.width + 2 * Self.margin) / Self.cell)
        rows = Int((size.height + 2 * Self.margin) / Self.cell)
        squares = Array(repeating: Self.sea, count: columns * rows)
        codes = countries.map(\.code)
        for path in land { fill(path, with: Self.otherLand) }
        for (index, country) in countries.enumerated() { fill(country.path, with: UInt8(index + 1)) }
    }

    /// The number of the country at a map point, or `sea` or `otherLand`.
    func owner(at point: CGPoint) -> UInt8 {
        let column = Int((point.x + Self.margin) / Self.cell), row = Int((point.y + Self.margin) / Self.cell)
        guard column >= 0, column < columns, row >= 0, row < rows else { return Self.sea }
        return squares[row * columns + column]
    }

    /// Adds rivers, which have no area to fill.
    mutating func mark(_ lines: [[CGPoint]]) {
        for line in lines {
            for (a, b) in zip(line, line.dropFirst()) {
                let count = max(1, Int(hypot(b.x - a.x, b.y - a.y) / Self.cell))
                for index in 0...count {
                    let share = CGFloat(index) / CGFloat(count)
                    let column = Int((a.x + (b.x - a.x) * share + Self.margin) / Self.cell)
                    let row = Int((a.y + (b.y - a.y) * share + Self.margin) / Self.cell)
                    if column >= 0, column < columns, row >= 0, row < rows { squares[row * columns + column] = Self.otherLand }
                }
            }
        }
    }

    /// Whether anything but sea is in a part of the map.
    func isMarked(in area: CGRect) -> Bool {
        let left = max(Int((area.minX + Self.margin) / Self.cell), 0), right = min(Int((area.maxX + Self.margin) / Self.cell), columns - 1)
        let top = max(Int((area.minY + Self.margin) / Self.cell), 0), bottom = min(Int((area.maxY + Self.margin) / Self.cell), rows - 1)
        guard left <= right, top <= bottom else { return false }
        return (top...bottom).contains { row in (left...right).contains { squares[row * columns + $0] != Self.sea } }
    }

    /// Goes through the squares row by row, and in each from one crossing of the outline to the next.
    private mutating func fill(_ path: Path, with owner: UInt8) {
        path.forEachRow(every: Self.cell, from: Self.cell / 2 - Self.margin, count: rows) { row, crossings in
            for index in stride(from: 0, to: crossings.count - 1, by: 2) {
                let left = crossings[index], right = crossings[index + 1]
                let first = max(Int(((left + Self.margin) / Self.cell - 0.5).rounded(.up)), 0)
                let last = min(Int(((right + Self.margin) / Self.cell - 0.5).rounded(.down)), columns - 1)
                guard first <= last else { continue }
                for column in first...last { squares[row * columns + column] = owner }
            }
        }
    }
}

extension Path {
    /// Where the outline crosses each of a number of horizontal lines, from left to right. A line
    /// is inside from every odd crossing to the next one.
    func forEachRow(every step: CGFloat, from top: CGFloat, count: Int, _ body: (_ row: Int, _ crossings: [CGFloat]) -> Void) {
        var crossings: [Int: [CGFloat]] = [:]
        func add(_ a: CGPoint, _ b: CGPoint) {
            guard a.y != b.y else { return }
            let (upper, lower) = a.y < b.y ? (a, b) : (b, a)
            let first = max(Int(((upper.y - top) / step).rounded(.up)), 0)
            let last = min(Int(((lower.y - top) / step).rounded(.up)) - 1, count - 1)
            guard first <= last else { return }
            for row in first...last {
                let y = top + CGFloat(row) * step
                crossings[row, default: []].append(upper.x + (lower.x - upper.x) * (y - upper.y) / (lower.y - upper.y))
            }
        }
        var start = CGPoint.zero, last = CGPoint.zero
        forEach { element in
            switch element {
            case .move(let corner):
                start = corner
                last = corner
            case .line(let corner):
                add(last, corner)
                last = corner
            case .closeSubpath:
                add(last, start)
                last = start
            default: break  // The outlines have no curves.
            }
        }
        for (row, found) in crossings { body(row, found.sorted()) }
    }
}
