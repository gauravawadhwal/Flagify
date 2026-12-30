import UIKit
import XCTest
@testable import Flagify

/// Checks the names that are placed for what is on screen, once the map has been zoomed or moved.
@MainActor
final class VisibleNamesTests: XCTestCase {
    private static let maps = ContinentMap.loadAll()
    private var maps: [Continent: ContinentMap] { Self.maps }

    /// Roughly the map's size on an iPhone.
    private let view = CGSize(width: 362, height: 400)
    private var button: CGRect { CGRect(x: view.width - 60, y: view.height - 60, width: 60, height: 60) }

    /// Close to the real font, but the same on every system.
    private func measure(_ lines: [String]) -> CGSize {
        CGSize(width: CGFloat(lines.map(\.count).max() ?? 0) * 6 + 4, height: CGFloat(lines.count) * 13)
    }

    private func measure(_ lines: [String], isSmall: Bool) -> CGSize {
        let size = measure(lines)
        return isSmall ? CGSize(width: (size.width * 0.86).rounded(.up), height: size.height * 11 / 13) : size
    }

    private func names(on map: ContinentMap) -> [String: MapLabel] {
        MapLabel.place(on: map, wholeScale: MapCamera(map.bounds).scale(in: view), measure: measure)
    }

    private func camera(_ map: ContinentMap, on code: String, zoom: CGFloat) -> MapCamera {
        MapCamera(map.bounds, zoom: zoom, center: map.shapes[code]!.dot).within(map.bounds, in: view)
    }

    /// The frames of every name in this view by its code, and the ones that were added.
    private func fill(_ map: ContinentMap, _ camera: MapCamera, names: [String: MapLabel], around kept: VisibleNames.Extras = .init())
        -> (frames: [String: CGRect], extras: VisibleNames.Extras) {
        var visible = VisibleNames(map: map, camera: camera, view: view, taken: [button])
        let extras = visible.fill(around: kept, countryNames: names, measure: measure)
        let transform = camera.transform(in: view), scale = camera.scale(in: view)
        var frames = extras.frames(transform)
        for (code, label) in names where frames[code] == nil && label.minScale <= scale {
            let frame = label.frame(transform)
            if VisibleNames.strength(frame, in: view, clearOf: [button]) == 1, !frames.values.contains(where: { $0.intersects(frame) }) {
                frames[code] = frame
            }
        }
        return (frames, extras)
    }

    func testTheGridKnowsTheCountries() {
        for map in maps.values {
            XCTAssertEqual(Set(map.grid.codes), Set(map.shapes.keys))
            for (code, shape) in map.shapes where shape.size > 150 {
                let owner = map.grid.owner(at: shape.dot)
                XCTAssertTrue(owner > 0 && Int(owner) <= map.grid.codes.count && map.grid.codes[Int(owner) - 1] == code, code)
            }
            XCTAssertEqual(map.grid.owner(at: CGPoint(x: -99_999, y: 0)), LandGrid.sea)
        }
    }

    /// However far the map is zoomed in, a country with room for its name in view has it there.
    func testCountriesInViewAreNamed() {
        for (continent, map) in maps {
            let names = names(on: map)
            for zoom in [1.5, 2, 3, 4.5] as [CGFloat] {
                var seen = 0, bare: Set<String> = []
                for center in map.places.map(\.code) {
                    let camera = camera(map, on: center, zoom: zoom), found = fill(map, camera, names: names)
                    // How much of each country is in view, in squares of ten points.
                    let back = camera.transform(in: view).inverted()
                    var parts: [UInt8: Int] = [:]
                    for x in stride(from: 15, to: view.width - 10, by: 10) {
                        for y in stride(from: 15, to: view.height - 10, by: 10) {
                            parts[map.grid.owner(at: CGPoint(x: x, y: y).applying(back)), default: 0] += 1
                        }
                    }
                    for (owner, part) in parts where owner != LandGrid.sea && owner != LandGrid.otherLand && part >= 30 {
                        let code = map.grid.codes[Int(owner) - 1]
                        seen += 1
                        if found.frames[code] == nil { bare.insert("\(code) from \(center)") }
                    }
                }
                XCTAssertLessThan(Double(bare.count), 0.06 * Double(max(seen, 20)),
                                  "\(continent.rawValue) at \(zoom), of \(seen): \(bare.sorted())")
            }
        }
    }

    func testNamesStayApartAndInView() {
        for (continent, map) in maps {
            let names = names(on: map)
            for zoom in [1, 1.5, 2.5, 5] as [CGFloat] {
                for center in map.places.map(\.code) {
                    let extras = fill(map, camera(map, on: center, zoom: zoom), names: names)
                    let frames = extras.frames.sorted { $0.key < $1.key }
                    for (index, (code, frame)) in frames.enumerated() {
                        let place = "\(code) from \(center) in \(continent.rawValue) at \(zoom)"
                        XCTAssertTrue(VisibleNames.isWhole(frame.insetBy(dx: 0.01, dy: 0.01), in: view, clearOf: [button]), place)
                        XCTAssertFalse(frames[..<index].contains { $0.value.insetBy(dx: 0.01, dy: 0.01).intersects(frame) }, place)
                    }
                }
            }
        }
    }

    /// A name shouldn't wander about its country while the map moves.
    func testNamesStayWhereTheyAre() {
        let map = maps[.asia]!, names = names(on: map)
        let camera = camera(map, on: "in", zoom: 3), first = fill(map, camera, names: names).extras
        XCTAssertGreaterThan(first.countries.count, 2)
        let moved = camera.panned(by: CGSize(width: 12, height: -9), in: view)
        let second = fill(map, moved, names: names, around: first).extras
        let frames = first.frames(moved.transform(in: view))
        for extra in first.countries where VisibleNames.isWhole(frames[extra.id] ?? .zero, in: view, clearOf: [button]) {
            XCTAssertTrue(second.countries.contains(extra), extra.id)
        }
    }

    /// Smaller letters are only for as long as there is no room for the usual ones.
    func testSmallNamesGrow() {
        var count = 0
        for map in maps.values {
            let names = names(on: map)
            for code in map.places.map(\.code) {
                let first = fill(map, camera(map, on: code, zoom: 1.5), names: names).extras
                guard first.countries.contains(where: { $0.id == code && $0.isSmall }) else { continue }
                count += 1
                let second = fill(map, camera(map, on: code, zoom: 8), names: names, around: first)
                XCTAssertFalse(second.extras.countries.contains { $0.id == code && $0.isSmall }, code)
            }
        }
        XCTAssertGreaterThan(count, 3)
    }

    /// France isn't named on Corsica while there is more of it, nor a country on its neighbour.
    func testNamesAreOnTheirOwnCountry() {
        for (continent, map) in maps {
            let names = names(on: map)
            for center in map.places.map(\.code) {
                for extra in fill(map, camera(map, on: center, zoom: 2.2), names: names).extras.countries {
                    let owner = map.grid.owner(at: extra.label.anchor)
                    XCTAssertTrue(owner != LandGrid.sea && map.grid.codes.indices.contains(Int(owner) - 1)
                        && map.grid.codes[Int(owner) - 1] == extra.id, "\(extra.id) from \(center) in \(continent.rawValue)")
                }
            }
        }
        let europe = maps[.europe]!, corsica = CGPoint(x: europe.shapes["it"]!.dot.x, y: europe.shapes["it"]!.dot.y)
        let camera = MapCamera(europe.bounds, zoom: 2.2, center: corsica).within(europe.bounds, in: view)
        if let france = fill(europe, camera, names: names(on: europe)).extras.countries.first(where: { $0.id == "fr" }) {
            XCTAssertLessThan(france.label.anchor.y, europe.shapes["mc"]!.dot.y, "on the mainland")
        }
    }

    /// Looking around in the game never gives the answer away, or hides it.
    func testTheGameKeepsItsSecrets() {
        for (continent, map) in maps {
            let landmarks = LandmarkMap.all[continent]!, bounds = landmarks.bounds(on: map)
            for shape in landmarks.shapes {
                let secrets = CountryHints.secrets(for: shape.landmark, on: map)
                var cover = LandGrid(size: map.size, land: [shape.area], countries: [])
                cover.mark(shape.lines)
                if let point = shape.lines.first?.first { XCTAssertTrue(cover.isMarked(in: CGRect(origin: point, size: .zero)), shape.landmark.name) }
                let camera = MapCamera(framing: shape.focus, within: bounds, in: view)
                    .zoomed(by: 1.5, around: CGPoint(x: view.width / 2, y: view.height / 2), in: view)
                let back = camera.transform(in: view).inverted()
                var visible = VisibleNames(map: map, camera: camera, view: view, taken: CountryHints.buttons(in: view))
                let extras = visible.fill(around: .init(), countryNames: [:], skipping: secrets, measure: measure,
                                          avoiding: { cover.isMarked(in: $0.applying(back)) })
                XCTAssertTrue(extras.landmarks.isEmpty)
                for extra in extras.countries {
                    XCTAssertFalse(secrets.contains(extra.id), "\(extra.id) for \(shape.landmark.name)")
                    XCTAssertFalse(shape.contains(extra.label.anchor), "\(extra.id) is on \(shape.landmark.name)")
                }
            }
        }
    }

    /// In the atlas, a landmark is named on the part of it that is in view.
    func testLandmarksInViewAreNamed() {
        let map = maps[.africa]!, landmarks = LandmarkMap.all[.africa]!, bounds = landmarks.bounds(on: map)
        let whole = MapCamera(bounds).scale(in: view)
        let names = landmarks.placeLabels(wholeScale: whole) { lines, _ in measure(lines) }
        for code in ["eg", "mr", "ml", "ly"] {
            let camera = MapCamera(bounds, zoom: 4, center: map.shapes[code]!.dot).within(bounds, in: view)
            var visible = VisibleNames(map: map, camera: camera, view: view, taken: [])
            let extras = visible.fill(around: .init(), landmarks: landmarks, landmarkNames: names, countryNames: [:], namesCountries: false,
                                      measureLandmark: { lines, _ in measure(lines) }, measure: measure)
            let own = names["sahara"]!
            XCTAssertTrue(extras.landmarks.contains { $0.id == "sahara" }
                || VisibleNames.isWhole(own.frame(camera.transform(in: view)), in: view, clearOf: []), code)
            XCTAssertTrue(extras.countries.isEmpty)
        }
    }

    func testNamesFadeAtTheEdge() {
        let frame = CGRect(x: 100, y: 100, width: 50, height: 13)
        XCTAssertEqual(VisibleNames.strength(frame, in: view, clearOf: [button]), 1)
        XCTAssertEqual(VisibleNames.strength(frame.offsetBy(dx: -110, dy: 0), in: view, clearOf: [button]), 0, "cut off")
        XCTAssertEqual(VisibleNames.strength(CGRect(x: 320, y: 360, width: 30, height: 13), in: view, clearOf: [button]), 0, "under the button")
    }
}
