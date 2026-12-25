import SwiftUI
import UIKit

/// A country's name on the map: where it goes, and how far to zoom in before it shows.
///
/// The text keeps its size while the map grows, so two names that overlap come apart at
/// some scale. Working that scale out once per map means that names appear one by one
/// while zooming in, and never jump around or vanish again.
struct MapLabel: Equatable {
    let lines: [String]
    /// The map point the name belongs to.
    let anchor: CGPoint
    /// From there to the middle of the text, in points on screen. Zero for a name on top
    /// of its country.
    let offset: CGSize
    /// The text's size on screen.
    let size: CGSize
    /// The scale (points on screen per map unit) from which there is room for it.
    var minScale: CGFloat = 0

    /// The middle of the text on screen.
    func center(_ transform: CGAffineTransform) -> CGPoint {
        let point = anchor.applying(transform)
        return CGPoint(x: point.x + offset.width, y: point.y + offset.height)
    }

    func frame(_ transform: CGAffineTransform) -> CGRect {
        let center = center(transform)
        return CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                      width: size.width, height: size.height)
    }
}

// MARK: - Placing

extension MapLabel {
    /// Places every name on a map, keyed by country code. Larger countries go first.
    /// - Parameter wholeScale: The scale at which the whole continent is in view.
    static func place(on map: ContinentMap, wholeScale: CGFloat,
                      measure: ([String]) -> CGSize) -> [String: MapLabel] {
        guard wholeScale > 0 else { return [:] }
        let sorted = map.countries.compactMap { country in
            map.shapes[country.code].map { (country: country, shape: $0) }
        }.sorted { ($1.shape.size, $0.country.code) < ($0.shape.size, $1.country.code) }

        var placed: [String: MapLabel] = [:]
        for (country, shape) in sorted {
            let lines = wrapped(country.name)
            let isIsland = map.neighbours[country.code]?.isEmpty ?? true
            let otherDots = map.shapes.filter { $0.key != country.code }.map {
                MapLabel(lines: [], anchor: $0.value.dot, offset: .zero, size: CGSize(width: 5, height: 5))
            }
            var best: MapLabel?
            for var label in spots(for: shape, isIsland: isIsland, lines: lines, size: measure(lines),
                                   wholeScale: wholeScale) {
                // Names of large countries may cover a dot. Smaller ones would look like its name.
                if label.offset != .zero || shape.isSpeck {
                    for dot in otherDots { label.minScale = max(label.minScale, label.scaleClear(of: dot)) }
                }
                for other in placed.values { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                label.minScale = max(label.minScale, label.scaleInside(map.size))
                // The first spots are the nicest, so a later one has to be clearly better.
                if best.map({ label.minScale < $0.minScale * 0.98 }) ?? true { best = label }
            }
            placed[country.code] = best
        }
        return placed
    }

    /// Where a name could go, best first: on the country, or beside it if it is small.
    private static func spots(for shape: ContinentMap.Shape, isIsland: Bool, lines: [String], size: CGSize,
                              wholeScale: CGFloat) -> [MapLabel] {
        var spots: [MapLabel] = []
        if shape.size >= 60 {
            // It may stick out a little, as names do on printed maps.
            let fits = max(size.width / (1.35 * shape.size), size.height / (0.75 * shape.size))
            spots.append(MapLabel(lines: lines, anchor: shape.dot, offset: .zero, size: size,
                                  minScale: max(fits, wholeScale)))
        }
        if isIsland || shape.isSpeck {
            // On land it covers the neighbours, so it waits until there is more room.
            let minScale = wholeScale * (isIsland ? 1 : 2.5)
            let isSpread = max(shape.focus.width, shape.focus.height) * wholeScale > 16
            let area = isSpread ? CGRect(origin: shape.dot, size: .zero) : shape.focus
            let x = size.width / 2 + 4, y = size.height / 2 + 3
            let sides: [(CGPoint, CGSize)] = [
                (CGPoint(x: area.maxX, y: area.midY), CGSize(width: x, height: 0)),
                (CGPoint(x: area.minX, y: area.midY), CGSize(width: -x, height: 0)),
                (CGPoint(x: area.midX, y: area.maxY), CGSize(width: 0, height: y)),
                (CGPoint(x: area.midX, y: area.minY), CGSize(width: 0, height: -y))
            ]
            spots += sides.map {
                MapLabel(lines: lines, anchor: $0.0, offset: $0.1, size: size, minScale: minScale)
            }
        }
        return spots
    }

    /// The scale from which this and another label no longer overlap, or 0 if they never do.
    func scaleClear(of other: MapLabel) -> CGFloat {
        var from: CGFloat = 0, to = CGFloat.infinity
        let axes: [(CGFloat, CGFloat, CGFloat)] = [
            (anchor.x - other.anchor.x, offset.width - other.offset.width, (size.width + other.size.width) / 2),
            (anchor.y - other.anchor.y, offset.height - other.offset.height, (size.height + other.size.height) / 2)
        ]
        // On each axis they overlap while |apart * scale + shift| < reach.
        for (apart, shift, reach) in axes {
            if abs(apart) < 0.001 {
                if abs(shift) >= reach { return 0 }
                continue
            }
            let ends = [(-reach - shift) / apart, (reach - shift) / apart].sorted()
            from = max(from, ends[0])
            to = min(to, ends[1])
        }
        return to > from ? to : 0
    }

    /// The scale from which the name isn't cut off at the edge of the map.
    private func scaleInside(_ map: CGSize) -> CGFloat {
        let left = (size.width / 2 - offset.width) / max(anchor.x, 1)
        let right = (size.width / 2 + offset.width) / max(map.width - anchor.x, 1)
        let top = (size.height / 2 - offset.height) / max(anchor.y, 1)
        let bottom = (size.height / 2 + offset.height) / max(map.height - anchor.y, 1)
        return max(left, right, top, bottom)
    }

    /// Splits a long name into two lines of similar length.
    static func wrapped(_ name: String) -> [String] {
        guard name.count > 11 else { return [name] }
        let words = name.split(separator: " ").map(String.init)
        let splits = (1..<max(words.count, 1)).map {
            [words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")]
        }
        return splits.min { max($0[0].count, $0[1].count) < max($1[0].count, $1[1].count) } ?? [name]
    }
}

// MARK: - Text

/// How names look on the map. Follows the text size chosen in Settings, up to a point.
struct MapLabelStyle {
    let uiFont: UIFont
    var font: Font { Font(uiFont as CTFont) }
    var lineHeight: CGFloat { uiFont.lineHeight }

    init() {
        uiFont = UIFontMetrics(forTextStyle: .caption2)
            .scaledFont(for: .systemFont(ofSize: 10.5, weight: .semibold), maximumPointSize: 15)
    }

    func measure(_ lines: [String]) -> CGSize {
        let widths = lines.map { ($0 as NSString).size(withAttributes: [.font: uiFont]).width }
        // Some air on either side.
        return CGSize(width: ceil(widths.max() ?? 0) + 4, height: ceil(lineHeight * CGFloat(lines.count)))
    }

    /// Draws a name with an edge in the background's colour, so borders don't run into it.
    func draw(_ label: MapLabel, at center: CGPoint, opacity: Double = 1, color: Color = .primary,
              edge: Color = MapColors.nameEdge, in context: GraphicsContext) {
        var context = context
        context.opacity = opacity
        let top = center.y - lineHeight * CGFloat(label.lines.count - 1) / 2
        for (index, line) in label.lines.enumerated() {
            let point = CGPoint(x: center.x, y: top + lineHeight * CGFloat(index))
            let outline = context.resolve(Text(line).font(font).foregroundColor(edge))
            let corners: [(CGFloat, CGFloat)] = [(-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)]
            for (x, y) in corners {
                context.draw(outline, at: CGPoint(x: point.x + x, y: point.y + y))
            }
            context.draw(context.resolve(Text(line).font(font).foregroundColor(color)), at: point)
        }
    }
}
