import SwiftUI

/// Which capitals a map shows.
struct CapitalMarks: Equatable {
    /// Stars on every place that has a capital, or only on the lit-up one.
    var showsAll = false
    /// A star on the lit-up place. In the quiz that would give the answer away.
    var showsTarget = true
    /// Whether the star of the lit-up place has its name beside it.
    var namesTarget = true
}

/// The star that marks a capital.
enum CapitalStar {
    /// How far its points are from the middle, in points on screen.
    static let radius: CGFloat = 5
    static let targetRadius: CGFloat = 7.5

    static func path(at center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            for corner in 0..<10 {
                let angle = CGFloat(corner) * .pi / 5
                let reach = corner.isMultiple(of: 2) ? radius : radius * 0.45
                let point = CGPoint(x: center.x + reach * sin(angle), y: center.y - reach * cos(angle))
                if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
    }

    static func draw(at center: CGPoint, isTarget: Bool, opacity: Double = 1, in context: GraphicsContext) {
        var context = context
        context.opacity = opacity
        let star = path(at: center, radius: isTarget ? targetRadius : radius)
        // The outline comes first, so it doesn't eat into the points.
        context.stroke(star, with: .color(isTarget ? .black.opacity(0.75) : Color(MapColors.nameEdge)),
                       style: StrokeStyle(lineWidth: isTarget ? 2 : 2.5, lineJoin: .round))
        context.fill(star, with: .color(isTarget ? Color(.systemYellow) : .primary))
    }

    /// Where the name of the lit-up capital goes: beside its star, clear of what is taken
    /// and inside the map, if there is such a place.
    static func nameCenter(besides star: CGPoint, size: CGSize, clearOf taken: [CGRect],
                           fits: (CGRect) -> Bool) -> CGPoint? {
        let x = targetRadius + 3 + size.width / 2, y = targetRadius + 2 + size.height / 2
        let sides: [(CGFloat, CGFloat)] = [(x, 0), (-x, 0), (0, y), (0, -y)]
        let centers = sides.map { CGPoint(x: star.x + $0.0, y: star.y + $0.1) }
        return centers.first { center in
            let frame = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                               width: size.width, height: size.height)
            return fits(frame) && !taken.contains { $0.intersects(frame) }
        }
    }
}

// MARK: - All the capitals at once

/// The stars and names of a continent's capitals. Like the names of countries, they appear
/// one by one while zooming in, as soon as there is room for them.
struct CapitalLabels: Equatable {
    /// The scale from which each star is clear of the others, keyed by country code.
    var stars: [String: CGFloat] = [:]
    var names: [String: MapLabel] = [:]

    /// Larger countries go first.
    /// - Parameter wholeScale: The scale at which the whole continent is in view.
    static func place(on map: ContinentMap, wholeScale: CGFloat, measure: ([String]) -> CGSize) -> CapitalLabels {
        guard wholeScale > 0 else { return CapitalLabels() }
        let cities = map.places.compactMap { place -> (code: String, name: String, point: CGPoint, size: CGFloat)? in
            guard let capital = place.capital, let dot = capital.dot, let shape = map.shapes[place.code] else { return nil }
            return (code: place.code, name: capital.name, point: dot.point, size: shape.size)
        }.sorted { ($1.size, $0.code) < ($0.size, $1.code) }

        var labels = CapitalLabels()
        let starSize = CGSize(width: 2 * CapitalStar.radius, height: 2 * CapitalStar.radius)
        var stars: [MapLabel] = []
        for city in cities {
            var star = MapLabel(lines: [], anchor: city.point, offset: .zero, size: starSize, minScale: wholeScale)
            for other in stars { star.minScale = max(star.minScale, star.scaleClear(of: other)) }
            stars.append(star)
            labels.stars[city.code] = star.minScale
        }

        for (index, city) in cities.enumerated() {
            let lines = MapLabel.wrapped(city.name)
            let size = measure(lines)
            let x = size.width / 2 + CapitalStar.radius + 2, y = size.height / 2 + CapitalStar.radius + 1
            var best: MapLabel?
            for offset in [CGSize(width: x, height: 0), CGSize(width: -x, height: 0),
                           CGSize(width: 0, height: y), CGSize(width: 0, height: -y)] {
                var label = MapLabel(lines: lines, anchor: city.point, offset: offset, size: size,
                                     minScale: stars[index].minScale)
                for (other, star) in stars.enumerated() where other != index {
                    label.minScale = max(label.minScale, label.scaleClear(of: star))
                }
                for other in labels.names.values { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                label.minScale = max(label.minScale, label.scaleInside(map.bounds.frame))
                // The first sides read best, so a later one has to be clearly better.
                if best.map({ label.minScale < $0.minScale * 0.98 }) ?? true { best = label }
            }
            labels.names[city.code] = best
        }
        return labels
    }
}
