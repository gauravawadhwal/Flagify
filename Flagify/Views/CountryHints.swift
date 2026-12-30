import SwiftUI

/// The names of a few countries around the lit-up landmark, to help find it in the game.
///
/// Only the countries that it crosses or borders get one, so the rest of the map stays clean. The
/// other names come in when zooming in further.
enum CountryHints {
    struct Hint {
        let country: Country
        let label: MapLabel
    }

    /// How many names there are at most where the map stops.
    static let limit = 5
    /// With fewer names than this, the countries next door help out.
    static let enough = 3

    // MARK: - Which countries

    /// The countries on a map from the most useful to the least.
    struct Candidates {
        /// Those that the landmark crosses or borders.
        var touched: [Country]
        /// Those next door to them.
        var nextDoor: [Country]
        /// All others, the closest first.
        var others: [Country]
    }

    static func candidates(around shape: LandmarkMap.Shape, on map: ContinentMap) -> Candidates {
        let frame = CGRect(origin: .zero, size: map.size)
        let outline = shape.outline(every: 60)
        let points = (outline + shape.texture).filter(frame.contains)
        var hits: [String: Int] = [:]
        for point in points {
            for (code, country) in map.shapes where country.contains(point) { hits[code, default: 0] += 1 }
        }
        let most = CGFloat(max(hits.values.max() ?? 1, 1))
        /// Large and well-known countries say more than small ones that it happens to touch, and
        /// close ones more than far ones.
        func use(_ country: Country) -> CGFloat {
            guard let place = map.shapes[country.code] else { return 0 }
            let away = outline.map { hypot($0.x - place.dot.x, $0.y - place.dot.y) }.min() ?? 0
            let touching = hits[country.code].map { CGFloat($0) / most } ?? -away / 1_500
            return touching + min(place.size / 1_000, 1) * 0.5 + (Country.easyCodes.contains(country.code) ? 0.3 : 0)
                - (country.isTerritory ? 0.5 : 0)
        }
        let ranked = map.places.filter { !givesAway($0, shape.landmark) }
            .map { (country: $0, use: use($0)) }
            .sorted { ($0.use, $1.country.code) > ($1.use, $0.country.code) }
            .map(\.country)
        let nextDoor = Set(hits.keys.flatMap { map.neighbours[$0] ?? [] }).subtracting(hits.keys)
        return Candidates(
            touched: ranked.filter { hits[$0.code] != nil },
            nextDoor: ranked.filter { nextDoor.contains($0.code) },
            others: ranked.filter { hits[$0.code] == nil && !nextDoor.contains($0.code) && !$0.isTerritory }
        )
    }

    /// Codes of the countries on a map that would give the answer away.
    static func secrets(for landmark: Landmark, on map: ContinentMap) -> Set<String> {
        Set(map.places.filter { givesAway($0, landmark) }.map(\.code))
    }

    /// Whether a country's name contains the answer, like Brazil for the Brazilian Highlands.
    static func givesAway(_ country: Country, _ landmark: Landmark) -> Bool {
        if exceptions[landmark.id]?.contains(country.code) == true { return true }
        // "South" and the like say nothing by themselves.
        let common: Set = ["south", "north", "east", "west", "central", "great", "islands", "island", "saint", "republic",
                           "united", "ocean", "mountains", "desert", "river", "range", "highlands"]
        func words(_ names: [String]) -> [String] {
            names.flatMap { GuessMatcher.normalize($0).split(separator: " ").map(String.init) }
                .filter { $0.count >= 4 && !common.contains($0) }
        }
        let answer = words([landmark.name] + landmark.aliases)
        return words([country.name]).contains { word in
            answer.contains { $0 == word || ($0.count >= 5 && word.count >= 5 && $0.prefix(5) == word.prefix(5)) }
        }
    }

    /// The same, where the spelling differs too much to notice.
    private static let exceptions: [String: Set<String>] = ["norwegian-sea": ["no"], "guiana-highlands": ["gy"]]

    // MARK: - Where the names go

    /// The corners of the map that its two buttons cover.
    static func buttons(in view: CGSize) -> [CGRect] {
        [CGRect(x: 0, y: view.height - 56, width: 138, height: 56),
         CGRect(x: view.width - 60, y: view.height - 60, width: 60, height: 60)]
    }

    /// The names, each somewhere on its country where it hides nothing that matters.
    ///
    /// The text keeps its size while the map grows, so names that are clear of the landmark and of
    /// each other at this zoom stay clear when zooming in. `minScale` says how far they can shrink.
    /// - Parameters:
    ///   - camera: Where the map stops for this landmark.
    ///   - taken: Places in the view that are covered by buttons.
    static func place(around shape: LandmarkMap.Shape, on map: ContinentMap, camera: MapCamera, in view: CGSize,
                      clearOf taken: [CGRect], measure: ([String]) -> CGSize) -> [Hint] {
        let scale = camera.scale(in: view)
        guard scale > 0 else { return [] }
        let found = candidates(around: shape, on: map)
        // The others only come in when there would be no name at all.
        let countries = found.touched.map { (country: $0, most: limit) }
            + found.nextDoor.map { (country: $0, most: enough) } + found.others.map { (country: $0, most: 1) }
        let transform = camera.transform(in: view), back = transform.inverted()
        let edge = CGRect(origin: .zero, size: view).insetBy(dx: 5, dy: 5)
        let outline = shape.outline(every: 8 / scale)
            .filter(camera.visibleRect(in: view).insetBy(dx: -40 / scale, dy: -40 / scale).contains)

        // Every place in the view where a name could be centred, with the country it is on.
        var places: [String: [CGPoint]] = [:]
        let codes = Set(countries.map(\.country.code)), step: CGFloat = 13
        for y in stride(from: step, to: view.height, by: step) {
            for x in stride(from: step, to: view.width, by: step) {
                let point = CGPoint(x: x, y: y).applying(back)
                guard let code = map.shapes.first(where: { codes.contains($0.key) && $0.value.contains(point) })?.key
                else { continue }
                places[code, default: []].append(point)
            }
        }

        var hints: [Hint] = [], labels: [MapLabel] = []
        // The ring around a very small landmark keeps its size, like a name.
        let ring = MapLabel(lines: [], anchor: CGPoint(x: shape.focus.midX, y: shape.focus.midY), offset: .zero,
                            size: CGSize(width: 44, height: 44))
        let obstacles = LandmarkLayer.needsRing(shape, scale: scale) ? [ring] : []
        for (country, most) in countries where labels.count < most {
            guard let points = places[country.code], let outer = map.shapes[country.code] else { continue }
            // An island's name can also go in the sea beside it.
            let isIsland = map.neighbours[country.code]?.isEmpty ?? true
            let middle = CGPoint(x: points.map(\.x).reduce(0, +) / CGFloat(points.count),
                                 y: points.map(\.y).reduce(0, +) / CGFloat(points.count))
            // A short name such as New Zealand only gets two lines where one doesn't fit.
            for lines in [MapLabel.wrapped(country.fullName), MapLabel.split(country.fullName)] {
                let size = measure(lines)
                var best: (label: MapLabel, score: CGFloat)?
                let spots = points.map { MapLabel(lines: lines, anchor: $0, offset: .zero, size: size) }
                    + (isIsland ? besides(outer.focus, lines: lines, size: size) : [])
                for (index, var label) in spots.enumerated() {
                    let frame = label.frame(transform)
                    guard edge.contains(frame), !taken.contains(where: { $0.intersects(frame) }) else { continue }
                    let away = index >= points.count ? 0.25
                        : hypot(label.anchor.x - middle.x, label.anchor.y - middle.y) * scale / max(view.width, view.height)
                    // Even a perfect fit wouldn't beat the best one so far.
                    if let best, 1 - away <= best.score { continue }
                    for other in obstacles + labels { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                    guard label.minScale <= scale,
                          let fit = fit(frame, on: outer, avoiding: shape, map: map, back: back), fit >= 0.6,
                          best.map({ fit - away > $0.score }) ?? true else { continue }
                    // A sea reaches a little under the land, so there is room up to the coast.
                    label.minScale = max(label.minScale, label.scaleClear(of: outline, margin: shape.landmark.kind.isSea ? -2 : 5))
                    if label.minScale <= scale { best = (label, fit - away) }
                }
                if let best {
                    hints.append(Hint(country: country, label: best.label))
                    labels.append(best.label)
                    break
                }
            }
        }
        return hints
    }

    /// The names of all other countries, for zooming in on. None shows where the map stops for
    /// this landmark, and none gives the answer away.
    static func others(than hints: [Hint], around shape: LandmarkMap.Shape, on map: ContinentMap, camera: MapCamera,
                       in view: CGSize, measure: ([String]) -> CGSize) -> [Hint] {
        let scale = camera.scale(in: view), whole = MapCamera(camera.bounds).scale(in: view)
        guard scale > 0 else { return [] }
        let outline = shape.outline(every: 14 / scale), isSea = shape.landmark.kind.isSea
        return MapLabel.place(on: map, wholeScale: whole, among: .init(
            frame: camera.bounds.frame, minScale: scale * 1.1, patience: 4,
            labels: hints.map(\.label), skipped: secrets(for: shape.landmark, on: map).union(hints.map(\.country.code)),
            scaleClear: { label in
                // On top of mountains it would hide them however close the map gets.
                !isSea && shape.contains(label.anchor) ? .infinity
                    : label.scaleClear(of: outline, margin: isSea ? -2 : 5)
            }
        ), measure: measure).compactMap { code, label in Country.placeByCode[code].map { Hint(country: $0, label: label) } }
            .sorted { ($0.label.minScale, $0.country.code) < ($1.label.minScale, $1.country.code) }
    }

    /// Names to the right and left of an island, and below and above it. They stay right beside it
    /// when zooming in.
    private static func besides(_ island: CGRect, lines: [String], size: CGSize) -> [MapLabel] {
        let x = size.width / 2 + 5, y = size.height / 2 + 4
        let sides: [(CGPoint, CGSize)] = [
            (CGPoint(x: island.maxX, y: island.midY), CGSize(width: x, height: 0)),
            (CGPoint(x: island.minX, y: island.midY), CGSize(width: -x, height: 0)),
            (CGPoint(x: island.midX, y: island.maxY), CGSize(width: 0, height: y)),
            (CGPoint(x: island.midX, y: island.minY), CGSize(width: 0, height: -y))
        ]
        return sides.map { MapLabel(lines: lines, anchor: $0.0, offset: $0.1, size: size) }
    }

    /// How well a name sits on its country, from 0 to 1, or nil if it would cover the landmark.
    /// The sea is nearly as good as the country itself, but on a neighbour it would mislead.
    private static func fit(_ frame: CGRect, on country: ContinentMap.Shape, avoiding shape: LandmarkMap.Shape,
                            map: ContinentMap, back: CGAffineTransform) -> CGFloat? {
        var sum: CGFloat = 0
        let columns: [CGFloat] = [0, 0.25, 0.5, 0.75, 1], rows: [CGFloat] = [0.1, 0.9]
        for column in columns {
            for row in rows {
                let point = CGPoint(x: frame.minX + frame.width * column, y: frame.minY + frame.height * row).applying(back)
                if shape.contains(point) { return nil }
                sum += country.contains(point) ? 1 : map.isLand(at: point) ? 0 : 0.8
            }
        }
        return sum / CGFloat(columns.count * rows.count)
    }
}

extension MapLabel {
    /// The scale from which none of these points is under the name.
    func scaleClear(of points: [CGPoint], margin: CGFloat) -> CGFloat {
        let reach = CGSize(width: size.width + 2 * margin, height: size.height + 2 * margin)
        guard offset == .zero else {
            let body = MapLabel(lines: [], anchor: anchor, offset: offset, size: reach)
            return points.reduce(0) { max($0, body.scaleClear(of: $1)) }
        }
        // The same, only faster: there are thousands of points.
        return points.reduce(0) { scale, point in
            max(scale, min(reach.width / 2 / max(abs(point.x - anchor.x), 0.001),
                           reach.height / 2 / max(abs(point.y - anchor.y), 0.001)))
        }
    }
}

extension LandmarkMap.Shape {
    /// Points along a river and around every area, no further apart than `step`.
    func outline(every step: CGFloat) -> [CGPoint] {
        var points: [CGPoint] = []
        func add(from a: CGPoint, to b: CGPoint) {
            let count = max(1, (hypot(b.x - a.x, b.y - a.y) / step).rounded(.up))
            for index in 1...Int(count) {
                let share = CGFloat(index) / count
                points.append(CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share))
            }
        }
        for line in lines {
            points += line.prefix(1)
            for (a, b) in zip(line, line.dropFirst()) { add(from: a, to: b) }
        }
        var start = CGPoint.zero, last = CGPoint.zero
        area.forEach { element in
            switch element {
            case .move(let corner):
                points.append(corner)
                start = corner
                last = corner
            case .line(let corner):
                add(from: last, to: corner)
                last = corner
            case .closeSubpath:
                add(from: last, to: start)
                last = start
            default: break  // The outlines have no curves.
            }
        }
        return points
    }
}
