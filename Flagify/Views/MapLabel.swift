import SwiftUI
import UIKit

/// The name of a country or territory on the map: where it goes, and how far to zoom in before it shows.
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
    /// What else is on a map that shows more than the countries.
    struct Surroundings {
        /// The part of the map that is shown, which no name leaves.
        var frame: CGRect
        /// The scale from which there are names at all. The smallest countries wait a little longer.
        var minScale: CGFloat
        /// How many times closer than that a name may wait for `scaleClear`. If it takes longer,
        /// the name shows on top of whatever is there, but not before the smallest countries do.
        var patience: CGFloat = 1
        /// Names and marks that are there already.
        var labels: [MapLabel] = []
        /// Codes of the countries to leave out.
        var skipped: Set<String> = []
        /// The scale from which a name is clear of something that isn't a name.
        var scaleClear: ((MapLabel) -> CGFloat)?

        fileprivate var late: CGFloat { minScale * 1.5 }
    }

    /// Places every name on a map, keyed by country code. Larger countries go first.
    /// - Parameters:
    ///   - wholeScale: The scale at which the whole continent is in view.
    ///   - surroundings: Set when the names come second to something else on the map. They then
    ///     look for a free place all over their country.
    static func place(on map: ContinentMap, wholeScale: CGFloat, among surroundings: Surroundings? = nil,
                      measure: ([String]) -> CGSize) -> [String: MapLabel] {
        guard wholeScale > 0 else { return [:] }
        let frame = surroundings?.frame ?? map.bounds.frame
        let sorted = map.places.compactMap { country in
            surroundings?.skipped.contains(country.code) == true ? nil
                : map.shapes[country.code].map { (country: country, shape: $0) }
        }.sorted { ($1.shape.size, $0.country.code) < ($0.shape.size, $1.country.code) }

        var placed: [String: MapLabel] = [:]
        for (country, shape) in sorted {
            let lines = wrapped(country.fullName)
            let isIsland = map.neighbours[country.code]?.isEmpty ?? true
            let otherDots = map.shapes.filter { $0.key != country.code }.map {
                MapLabel(lines: [], anchor: $0.value.dot, offset: .zero, size: CGSize(width: 5, height: 5))
            }
            var best: MapLabel?, score = CGFloat.infinity
            let nice = spots(for: shape, isIsland: isIsland, lines: lines, size: measure(lines), wholeScale: wholeScale)
            let further = surroundings == nil ? [] : nice.first.map { shape.moreSpots(for: $0) } ?? []
            for (index, var label) in (nice + further).enumerated() {
                // Names of large countries may cover a dot. Smaller ones would look like its name.
                if label.offset != .zero || shape.isSpeck {
                    for dot in otherDots { label.minScale = max(label.minScale, label.scaleClear(of: dot)) }
                }
                for other in placed.values { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                for other in surroundings?.labels ?? [] { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                label.minScale = max(label.minScale, label.scaleInside(frame))
                // The first spots are the nicest, so a later one has to be clearly better.
                let limit = score * (index < nice.count ? 0.98 : 0.8)
                guard label.minScale < limit else { continue }
                var cost = label.minScale
                if let surroundings {
                    label.minScale = max(label.minScale, shape.isSpeck ? surroundings.late : surroundings.minScale)
                    let clear = surroundings.scaleClear?(label) ?? 0, most = surroundings.minScale * surroundings.patience
                    label.minScale = max(label.minScale, clear <= most ? clear : surroundings.late)
                    cost = clear <= most ? label.minScale : label.minScale + most
                }
                if cost < limit { (best, score) = (label, cost) }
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
            // It may stick out on either side, as names do on printed maps.
            let fits = max(size.width / (1.8 * shape.size), size.height / shape.size)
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
        scaleClear(of: other.anchor, offset: other.offset, size: other.size)
    }

    /// The same for anything that keeps its size on screen, or for just a point.
    func scaleClear(of point: CGPoint, offset otherOffset: CGSize = .zero, size otherSize: CGSize = .zero) -> CGFloat {
        let x = Self.overlap(apart: anchor.x - point.x, shift: offset.width - otherOffset.width,
                             reach: (size.width + otherSize.width) / 2)
        let y = Self.overlap(apart: anchor.y - point.y, shift: offset.height - otherOffset.height,
                             reach: (size.height + otherSize.height) / 2)
        let from = max(x.from, y.from), to = min(x.to, y.to)
        return to > from ? to : 0
    }

    /// On one axis they overlap while |apart * scale + shift| < reach.
    private static func overlap(apart: CGFloat, shift: CGFloat, reach: CGFloat) -> (from: CGFloat, to: CGFloat) {
        if abs(apart) < 0.001 { return abs(shift) >= reach ? (0, 0) : (0, .infinity) }
        let one = (-reach - shift) / apart, other = (reach - shift) / apart
        return (max(min(one, other), 0), max(one, other))
    }

    /// The scale from which the name isn't cut off at the edge of the map.
    func scaleInside(_ map: CGRect) -> CGFloat {
        let left = (size.width / 2 - offset.width) / max(anchor.x - map.minX, 1)
        let right = (size.width / 2 + offset.width) / max(map.maxX - anchor.x, 1)
        let top = (size.height / 2 - offset.height) / max(anchor.y - map.minY, 1)
        let bottom = (size.height / 2 + offset.height) / max(map.maxY - anchor.y, 1)
        return max(left, right, top, bottom)
    }

    /// Splits a long name into two lines of similar length.
    static func wrapped(_ name: String) -> [String] {
        name.count > 11 ? split(name) : [name]
    }

    /// The same for any name of more than one word.
    static func split(_ name: String) -> [String] {
        let words = name.split(separator: " ").map(String.init)
        let splits = (1..<max(words.count, 1)).map {
            [words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")]
        }
        return splits.min { max($0[0].count, $0[1].count) < max($1[0].count, $1[1].count) } ?? [name]
    }
}

private extension ContinentMap.Shape {
    /// Other places on the country, for when the middle is taken.
    func moreSpots(for label: MapLabel) -> [MapLabel] {
        guard label.offset == .zero else { return [] }
        let shares: [CGFloat] = [0.15, 0.32, 0.5, 0.68, 0.85]
        return shares.flatMap { y in shares.map { x in CGPoint(x: focus.minX + focus.width * x, y: focus.minY + focus.height * y) } }
            .filter(contains)
            .map { MapLabel(lines: label.lines, anchor: $0, offset: .zero, size: label.size, minScale: label.minScale) }
    }
}

// MARK: - Text

/// How names look on the map. Follows the text size chosen in Settings, up to a point.
struct MapLabelStyle {
    let uiFont: UIFont
    var font: Font { Font(uiFont as CTFont) }
    var lineHeight: CGFloat { uiFont.lineHeight }

    /// - Parameter isItalic: For the names of water, as on a printed map.
    /// - Parameter isSmall: For the names of small countries, where the usual size has no room.
    init(isItalic: Bool = false, weight: UIFont.Weight = .semibold, isSmall: Bool = false) {
        let size: CGFloat = isSmall ? 9 : 10.5
        var font = UIFont.systemFont(ofSize: size, weight: weight)
        if isItalic, let italic = font.fontDescriptor.withSymbolicTraits(.traitItalic) {
            font = UIFont(descriptor: italic, size: size)
        }
        uiFont = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: font, maximumPointSize: isSmall ? 13 : 15)
    }

    func measure(_ lines: [String]) -> CGSize {
        let widths = lines.map { ($0 as NSString).size(withAttributes: [.font: uiFont]).width }
        // Some air on either side.
        return CGSize(width: ceil(widths.max() ?? 0) + 4, height: ceil(lineHeight * CGFloat(lines.count)))
    }

    /// Where to draw the text first in another colour, to give it an edge. Without one,
    /// borders would run into it.
    private static let edges = [
        CGPoint(x: -0.8, y: -0.8), CGPoint(x: 0.8, y: -0.8), CGPoint(x: -0.8, y: 0.8), CGPoint(x: 0.8, y: 0.8)
    ]

    /// Draws a name straight onto the map.
    func draw(_ label: MapLabel, at center: CGPoint, color: Color = .primary, edge: Color = Color(MapColors.nameEdge),
              in context: GraphicsContext) {
        let top = center.y - lineHeight * CGFloat(label.lines.count - 1) / 2
        for (index, line) in label.lines.enumerated() {
            let point = CGPoint(x: center.x, y: top + lineHeight * CGFloat(index))
            let outline = context.resolve(Text(line).font(font).foregroundColor(edge))
            for shift in Self.edges {
                context.draw(outline, at: CGPoint(x: point.x + shift.x, y: point.y + shift.y))
            }
            context.draw(context.resolve(Text(line).font(font).foregroundColor(color)), at: point)
        }
    }

    /// The same as a picture. Moving dozens of pictures is far less work than laying out
    /// their text for every frame.
    func picture(of label: MapLabel, color: UIColor = .label, colorScheme: ColorScheme, displayScale: CGFloat) -> Picture {
        let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        let color = color.resolvedColor(with: traits)
        let edge = MapColors.nameEdge.resolvedColor(with: traits)
        let size = CGSize(width: label.size.width + 2, height: label.size.height + 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = displayScale
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for (index, line) in label.lines.enumerated() {
                let text = line as NSString
                let width = text.size(withAttributes: [.font: uiFont]).width
                let origin = CGPoint(x: (size.width - width) / 2, y: 1 + lineHeight * CGFloat(index))
                for shift in Self.edges {
                    text.draw(at: CGPoint(x: origin.x + shift.x, y: origin.y + shift.y),
                              withAttributes: [.font: uiFont, .foregroundColor: edge])
                }
                text.draw(at: origin, withAttributes: [.font: uiFont, .foregroundColor: color])
            }
        }
        return Picture(image: Image(uiImage: image), size: size, displayScale: displayScale)
    }

    struct Picture {
        let image: Image
        let size: CGSize
        let displayScale: CGFloat

        func draw(at center: CGPoint, opacity: Double, in context: GraphicsContext) {
            var context = context
            context.opacity = opacity
            // On whole pixels, or the text would blur.
            let x = ((center.x - size.width / 2) * displayScale).rounded() / displayScale
            let y = ((center.y - size.height / 2) * displayScale).rounded() / displayScale
            context.draw(image, in: CGRect(origin: CGPoint(x: x, y: y), size: size))
        }
    }
}
