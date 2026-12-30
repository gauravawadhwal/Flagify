import SwiftUI

/// The six groups used by Atlas mode. Raw values are the keys in MapShapes.json.
enum Continent: String, CaseIterable, Identifiable {
    case africa = "Africa"
    case asia = "Asia"
    case europe = "Europe"
    case northAmerica = "North America"
    case oceania = "Oceania"
    case southAmerica = "South America"

    var id: String { rawValue }

    /// The continent each country and territory is on in Atlas mode. Reads only the codes,
    /// which is much lighter than `ContinentMap.loadAll()`, and only once.
    static let byCountryCode: [String: Continent] = {
        let file = ContinentMap.readFile(as: [String: CountryCodes].self)
        var continents: [String: Continent] = [:]
        for continent in allCases {
            file[continent.rawValue]?.countries.keys.forEach { continents[$0] = continent }
        }
        return continents
    }()

    private struct CountryCodes: Decodable {
        struct Outline: Decodable {}
        let countries: [String: Outline]
    }
}

/// One continent's outlines, already projected onto a flat map that is
/// `ContinentMap.width` units wide with y growing downwards. Drawing is just scaling.
///
/// The data comes from Natural Earth via `scripts/build_map_shapes.py`.
struct ContinentMap {
    static let width: CGFloat = 10_000

    let continent: Continent
    let size: CGSize
    /// Land that isn't part of this continent's game: neighbours, and places where nobody
    /// lives permanently.
    let land: [Land]
    /// Outlines keyed by the code of the country or territory.
    let shapes: [String: Shape]
    /// The countries and territories on this map, in alphabetical order.
    let places: [Country]
    /// The places that touch each place, or surround it, keyed by code.
    let neighbours: [String: Set<String>]
    /// Which of `tintCount` colours each place has in the atlas. Neighbours never share one.
    let tints: [String: Int]
    /// What lies where, to place names by.
    let grid: LandGrid

    var countryCount: Int { places.count - territoryCount }
    var territoryCount: Int { places.filter(\.isTerritory).count }

    /// How far a pinch can go: until there is room for every name, also on the smallest iPhone.
    /// The islands of the Caribbean are so small and close together that they need by far the
    /// most, then come the capitals that face each other across the Congo and Vatican City.
    var maxZoom: CGFloat {
        switch continent {
        case .northAmerica: 80
        case .europe: 64
        case .africa: 50
        case .asia, .oceania, .southAmerica: 16
        }
    }

    var bounds: MapBounds { MapBounds(frame: CGRect(origin: .zero, size: size), maxZoom: maxZoom) }

    /// One piece of land, with its bounds so that drawing can skip it when it's out of view.
    struct Land {
        let path: Path
        let bounds: CGRect
    }

    struct Shape {
        let path: Path
        let bounds: CGRect
        /// A point on the country's largest piece of land.
        let dot: CGPoint
        /// The side of a square with the same area as the country.
        let size: CGFloat
        /// The part to zoom in on. Leaves out the outlying islands of larger countries.
        let focus: CGRect
        /// For small or scattered countries: an area around every island, to mark the spot.
        let halo: Path?
        /// For small countries: a zoomed-in picture for the magnifying circle.
        let closeUp: CloseUp?
    }

    /// A square, `CloseUp.width` units wide, centred on the country.
    struct CloseUp {
        static let width: CGFloat = 1_000
        /// How wide the same square is on the map.
        let side: CGFloat
        let country: Path
        let land: Path
    }
}

// MARK: - Loading

extension ContinentMap {
    /// Reads every continent from the app bundle. Takes a moment, so call it off the main thread.
    static func loadAll() -> [Continent: ContinentMap] {
        let file = readFile(as: [String: FileMap].self)
        var maps: [Continent: ContinentMap] = [:]
        for continent in Continent.allCases {
            if let entry = file[continent.rawValue] {
                maps[continent] = ContinentMap(continent: continent, file: entry)
            }
        }
        return maps
    }

    /// Decodes MapShapes.json, or just the parts of it that `type` has.
    fileprivate static func readFile<File: Decodable>(as type: File.Type) -> File {
        guard let url = Bundle.main.url(forResource: "MapShapes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(type, from: data)
        else { fatalError("MapShapes.json is missing from the app or can't be read") }
        return file
    }

    private init(continent: Continent, file: FileMap) {
        self.continent = continent
        size = CGSize(width: Self.width, height: file.height)
        land = file.land.map {
            let path = Path(rings: [$0])
            return Land(path: path, bounds: path.boundingRect)
        }
        shapes = file.countries.mapValues { entry in
            let path = Path(rings: entry.rings)
            return Shape(
                path: path,
                bounds: path.boundingRect,
                dot: CGPoint(x: entry.dot[0], y: entry.dot[1]),
                size: entry.size,
                focus: CGRect(x: entry.focus[0], y: entry.focus[1],
                              width: entry.focus[2] - entry.focus[0], height: entry.focus[3] - entry.focus[1]),
                halo: entry.halo.map { Path(rings: [$0]) },
                closeUp: entry.inset.map {
                    CloseUp(side: $0.side, country: Path(rings: $0.country), land: Path(rings: $0.land))
                }
            )
        }
        places = Country.allPlaces.filter { file.countries[$0.code] != nil }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        neighbours = Self.findNeighbours(in: shapes, outlines: file.countries.mapValues(\.rings))
        tints = Self.pickTints(for: neighbours)
        // The smallest last, so none disappears under the country around it.
        grid = LandGrid(size: size, land: land.map(\.path), countries: shapes.sorted { $0.value.size > $1.value.size }
            .map { (code: $0.key, path: $0.value.path) })
    }

    private struct FileMap: Decodable {
        let height: CGFloat
        let land: [[Int]]
        let countries: [String: FileShape]
    }

    private struct FileShape: Decodable {
        let rings: [[Int]]
        let dot: [Int]
        let size: CGFloat
        /// Left, top, right, bottom.
        let focus: [Int]
        let halo: [Int]?
        let inset: FileCloseUp?
    }

    private struct FileCloseUp: Decodable {
        let side: CGFloat
        let country: [[Int]]
        let land: [[Int]]
    }
}

// MARK: - Atlas colours

extension ContinentMap {
    /// Four are always enough for a flat map.
    static let tintCount = 4

    private struct GridPoint: Hashable {
        let x: Int
        let y: Int
    }

    /// Neighbours have identical points along their border, because the script simplifies
    /// all outlines together.
    private static func findNeighbours(in shapes: [String: Shape],
                                       outlines: [String: [[Int]]]) -> [String: Set<String>] {
        var neighbours = shapes.mapValues { _ in Set<String>() }
        func connect(_ a: String, _ b: String) {
            guard a != b else { return }
            neighbours[a]?.insert(b)
            neighbours[b]?.insert(a)
        }

        let points: [String: [GridPoint]] = outlines.mapValues { rings in
            rings.flatMap { ring in
                stride(from: 0, to: ring.count - 1, by: 2).map { GridPoint(x: ring[$0], y: ring[$0 + 1]) }
            }
        }
        var owners: [GridPoint: Set<String>] = [:]
        for (code, outline) in points {
            for point in outline { owners[point, default: []].insert(code) }
        }
        for codes in owners.values where codes.count > 1 {
            for a in codes { for b in codes { connect(a, b) } }
        }

        // The smallest ones may have lost their shared border, or lie just off a coast.
        for (code, shape) in shapes where shape.isSpeck {
            let reach = shape.size / 2 + 30
            for (other, outline) in points where other != code {
                let isNear = outline.contains {
                    hypot(CGFloat($0.x) - shape.dot.x, CGFloat($0.y) - shape.dot.y) <= reach
                }
                if isNear || shapes[other]?.contains(shape.dot) == true { connect(code, other) }
            }
        }
        return neighbours
    }

    /// Colours the most constrained country first, using the rarest colour that is free.
    private static func pickTints(for neighbours: [String: Set<String>]) -> [String: Int] {
        var tints: [String: Int] = [:]
        var uses: [Int: Int] = [:]
        func taken(around code: String) -> Set<Int> {
            Set((neighbours[code] ?? []).compactMap { tints[$0] })
        }
        while tints.count < neighbours.count {
            let next = neighbours.keys.filter { tints[$0] == nil }.min { a, b in
                let first = (-taken(around: a).count, -(neighbours[a]?.count ?? 0), a)
                let second = (-taken(around: b).count, -(neighbours[b]?.count ?? 0), b)
                return first < second
            }
            guard let next else { break }
            let used = taken(around: next)
            let tint = (0..<tintCount).filter { !used.contains($0) }
                .min { (uses[$0, default: 0], $0) < (uses[$1, default: 0], $1) } ?? 0
            tints[next] = tint
            uses[tint, default: 0] += 1
        }
        return tints
    }
}

// MARK: - Finding a country

extension ContinentMap.Shape {
    /// Too small to put a name on, or to share a border at this level of detail.
    var isSpeck: Bool { size < 130 }

    func contains(_ point: CGPoint) -> Bool {
        bounds.contains(point) && path.contains(point, eoFill: true)
    }

    /// Roughly how far a point outside the country is from its outline.
    func distance(to point: CGPoint) -> CGFloat {
        var nearest = hypot(dot.x - point.x, dot.y - point.y)
        path.forEach { element in
            switch element {
            case .move(let corner), .line(let corner):
                nearest = min(nearest, hypot(corner.x - point.x, corner.y - point.y))
            default: break
            }
        }
        return nearest
    }
}

extension ContinentMap {
    /// The country or territory a finger at `point` means, or nil for open sea and land
    /// outside this continent.
    /// - Parameter scale: Points on screen per map unit. Small countries are easier to hit
    ///   than they look.
    func country(at point: CGPoint, scale: CGFloat) -> Country? {
        guard scale > 0, let code = self.code(at: point, scale: scale) else { return nil }
        return places.first { $0.code == code }
    }

    /// Whether there is land at a point, on this continent or another.
    func isLand(at point: CGPoint) -> Bool {
        shapes.values.contains { $0.contains(point) }
            || land.contains { $0.bounds.contains(point) && $0.path.contains(point) }
    }

    private func code(at point: CGPoint, scale: CGFloat) -> String? {
        func toDot(_ shape: Shape) -> CGFloat { hypot(shape.dot.x - point.x, shape.dot.y - point.y) * scale }
        let touched = shapes.first { $0.value.contains(point) }

        // The smaller it looks, the wider the area around it that counts.
        let small = shapes.filter { toDot($0.value) < 16 - $0.value.size * scale }
            .min { toDot($0.value) < toDot($1.value) }
        if let small, touched.map({ toDot(small.value) < toDot($0.value) }) ?? true { return small.key }
        if let touched { return touched.key }
        if land.contains(where: { $0.bounds.contains(point) && $0.path.contains(point) }) { return nil }

        // Just off the coast.
        let reach = 24 / scale
        return shapes.filter { $0.value.bounds.insetBy(dx: -reach, dy: -reach).contains(point) }
            .map { (code: $0.key, distance: $0.value.distance(to: point)) }
            .filter { $0.distance <= reach }
            .min { $0.distance < $1.distance }?.code
    }
}

private extension Path {
    /// Each ring is a flat list: x0, y0, x1, y1, …
    init(rings: [[Int]]) {
        self.init()
        for ring in rings where ring.count >= 2 {
            let points = stride(from: 0, to: ring.count - 1, by: 2).map {
                CGPoint(x: ring[$0], y: ring[$0 + 1])
            }
            if points.count == 1 {
                addEllipse(in: CGRect(x: points[0].x - 1, y: points[0].y - 1, width: 2, height: 2))
            } else {
                addLines(points)
                closeSubpath()
            }
        }
    }
}
