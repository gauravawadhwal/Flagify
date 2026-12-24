import SwiftUI

/// The six groups used by Map mode. Raw values are the keys in MapShapes.json.
enum Continent: String, CaseIterable, Identifiable {
    case africa = "Africa"
    case asia = "Asia"
    case europe = "Europe"
    case northAmerica = "North America"
    case oceania = "Oceania"
    case southAmerica = "South America"

    var id: String { rawValue }

    /// The continent each country is on in Map mode. Reads only the country codes, which is
    /// much lighter than `ContinentMap.loadAll()`, and only once.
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
    /// Land that isn't part of this continent's game: neighbours and territories.
    let land: Path
    /// Outlines keyed by country code.
    let shapes: [String: Shape]
    /// The countries on this map, in alphabetical order.
    let countries: [Country]

    struct Shape {
        let path: Path
        /// A point on the country's largest piece of land.
        let dot: CGPoint
        /// Too small to see on the whole map, so it is drawn as a dot too.
        let isSpeck: Bool
        /// For small or scattered countries: an area around every island, to mark the spot.
        let halo: Path?
        /// For small countries: a zoomed-in picture for the magnifying circle.
        let closeUp: CloseUp?
    }

    /// A square, `CloseUp.width` units wide, centred on the country.
    struct CloseUp {
        static let width: CGFloat = 1_000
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
        land = Path(rings: file.land)
        shapes = file.countries.mapValues { entry in
            Shape(
                path: Path(rings: entry.rings),
                dot: CGPoint(x: entry.dot[0], y: entry.dot[1]),
                isSpeck: entry.speck ?? false,
                halo: entry.halo.map { Path(rings: [$0]) },
                closeUp: entry.inset.map {
                    CloseUp(country: Path(rings: $0.country), land: Path(rings: $0.land))
                }
            )
        }
        countries = Country.all.filter { file.countries[$0.code] != nil }
    }

    private struct FileMap: Decodable {
        let height: CGFloat
        let land: [[Int]]
        let countries: [String: FileShape]
    }

    private struct FileShape: Decodable {
        let rings: [[Int]]
        let dot: [Int]
        let speck: Bool?
        let halo: [Int]?
        let inset: FileCloseUp?
    }

    private struct FileCloseUp: Decodable {
        let country: [[Int]]
        let land: [[Int]]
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
