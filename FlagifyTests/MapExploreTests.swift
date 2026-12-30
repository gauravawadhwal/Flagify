import UIKit
import XCTest
@testable import Flagify

/// Checks the atlas: its colours, which country a tap means, where the names go, and
/// where the map moves to.
@MainActor
final class MapExploreTests: XCTestCase {

    private static let maps = ContinentMap.loadAll()
    private var maps: [Continent: ContinentMap] { Self.maps }

    /// Roughly the map's size on an iPhone, a small iPhone, and an iPad.
    private let views = [CGSize(width: 353, height: 450), CGSize(width: 335, height: 330), CGSize(width: 780, height: 800)]

    // MARK: - Colours

    func testNeighboursNeverShareAColour() {
        for map in maps.values {
            XCTAssertEqual(map.tints.count, map.places.count)
            XCTAssertTrue(map.tints.values.allSatisfy { (0..<ContinentMap.tintCount).contains($0) })
            for (code, others) in map.neighbours {
                for other in others { XCTAssertNotEqual(map.tints[code], map.tints[other], "\(code) and \(other)") }
            }
        }
        XCTAssertEqual(MapColors.tints.count, ContinentMap.tintCount)
    }

    func testNeighboursAreTheRealOnes() {
        XCTAssertEqual(maps[.europe]!.neighbours["pt"], ["es"])
        XCTAssertEqual(maps[.europe]!.neighbours["va"], ["it"])
        XCTAssertEqual(maps[.africa]!.neighbours["ls"], ["za"])
        XCTAssertEqual(maps[.africa]!.neighbours["mg"], [])
        XCTAssertEqual(maps[.southAmerica]!.neighbours["uy"], ["ar", "br"])
    }

    // MARK: - Taps

    func testEveryCountryCanBeTapped() {
        for view in views {
            for map in maps.values {
                let scale = MapCamera(map).scale(in: view)
                for country in map.places {
                    // Off the grid, as in ContinentMapTests.testDotsAreInsideTheirCountries.
                    let dot = map.shapes[country.code]!.dot
                    let tapped = map.country(at: CGPoint(x: dot.x + 0.5, y: dot.y + 0.5), scale: scale)
                    XCTAssertEqual(tapped, country)
                }
            }
        }
    }

    func testSmallCountriesAreEasierToHitThanTheyLook() {
        let europe = maps[.europe]!
        let scale = MapCamera(europe).scale(in: views[0])
        func tap(_ code: String, x: CGFloat, y: CGFloat) -> String? {
            let dot = europe.shapes[code]!.dot
            return europe.country(at: CGPoint(x: dot.x + x / scale, y: dot.y + y / scale), scale: scale)?.code
        }
        XCTAssertEqual(tap("mt", x: 10, y: 5), "mt")
        XCTAssertEqual(tap("va", x: 5, y: 0), "va")
        // But they don't take over the country around them.
        XCTAssertEqual(tap("it", x: 0, y: 0), "it")
    }

    func testTapsOnTheSeaAndOtherLandMeanNoCountry() {
        let africa = maps[.africa]!
        let scale = MapCamera(africa).scale(in: views[0])
        XCTAssertNil(africa.country(at: CGPoint(x: 1_500, y: 7_500), scale: scale), "the South Atlantic")
        let saudiArabia = CGPoint(x: 8_272, y: 1_673)
        XCTAssertTrue(africa.land.contains { $0.path.contains(saudiArabia) })
        XCTAssertNil(africa.country(at: saudiArabia, scale: scale), "on another continent")
    }

    func testTerritoriesCanBeTapped() {
        func tap(_ continent: Continent, x: CGFloat, y: CGFloat) -> String? {
            let map = maps[continent]!
            return map.country(at: CGPoint(x: x, y: y), scale: MapCamera(map).scale(in: views[0]))?.fullName
        }
        let guiana = maps[.southAmerica]!.shapes["gf"]!.dot
        XCTAssertEqual(tap(.southAmerica, x: guiana.x + 100.5, y: guiana.y + 50.5), "French Guiana (France)")
        // Its whole area, not only the part that Morocco doesn't control.
        XCTAssertEqual(tap(.africa, x: 1_693.5, y: 1_581.5), "Western Sahara (disputed)")
        XCTAssertEqual(tap(.africa, x: 2_649.5, y: 745.5), "Morocco")
    }

    func testNeighbouringIslandsCanBeToldApartWhenZoomedIn() {
        let america = maps[.northAmerica]!
        let scale = MapCamera(america).scale(in: views[0]) * america.maxZoom
        let islands = ["mf", "sx", "ai", "bl", "bq-sa", "bq-se", "kn"].map { america.shapes[$0]!.dot }
        for (index, a) in islands.enumerated() {
            for b in islands[..<index] { XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y) * scale, 8) }
        }
    }

    // MARK: - Names

    func testNamesNeverOverlapOrLeaveTheMap() {
        let style = MapLabelStyle()
        for view in views {
            for map in maps.values {
                let whole = MapCamera(map).scale(in: view)
                let labels = MapLabel.place(on: map, wholeScale: whole, measure: style.measure)
                XCTAssertEqual(labels.count, map.places.count)
                for step in 0...30 {
                    let scale = whole * pow(map.maxZoom, CGFloat(step) / 30)
                    let transform = CGAffineTransform(scaleX: scale, y: scale)
                    let edge = CGRect(x: 0, y: 0, width: map.size.width * scale, height: map.size.height * scale)
                        .insetBy(dx: -1, dy: -1)
                    let shown = labels.filter { $0.value.minScale <= scale }
                        .map { (code: $0.key, frame: $0.value.frame(transform).insetBy(dx: 0.1, dy: 0.1)) }
                    for (index, label) in shown.enumerated() {
                        XCTAssertTrue(edge.contains(label.frame), "\(label.code) is cut off")
                        for other in shown[..<index] {
                            XCTAssertFalse(label.frame.intersects(other.frame), "\(label.code) is on \(other.code)")
                        }
                    }
                }
            }
        }
    }

    func testMoreNamesShowWhenZoomedIn() {
        let style = MapLabelStyle()
        for map in maps.values {
            let whole = MapCamera(map).scale(in: views[0])
            let labels = MapLabel.place(on: map, wholeScale: whole, measure: style.measure)
            func count(_ zoom: CGFloat) -> Int { labels.values.filter { $0.minScale <= whole * zoom * 1.001 }.count }
            XCTAssertGreaterThanOrEqual(count(1), 4, map.continent.rawValue)
            // Oceania is mostly sea, so there may be room for all of it from the start.
            if map.continent != .oceania {
                XCTAssertGreaterThan(count(map.maxZoom), count(1), map.continent.rawValue)
            }
        }
    }

    func testZoomingInBringsOutEveryName() {
        // The regular text, and as large as names on the map get.
        for larger in [1, 1.45] as [CGFloat] {
            let measure = { (lines: [String]) -> CGSize in
                let size = MapLabelStyle().measure(lines)
                return CGSize(width: size.width * larger, height: size.height * larger)
            }
            for view in views {
                for map in maps.values {
                    let whole = MapCamera(map).scale(in: view)
                    let hidden = MapLabel.place(on: map, wholeScale: whole, measure: measure)
                        .filter { $0.value.minScale > whole * map.maxZoom }
                    XCTAssertEqual(hidden.keys.sorted(), [], "\(map.continent.rawValue) at \(view)")
                }
            }
        }
    }

    func testMostNamesComeOutEarly() {
        let style = MapLabelStyle()
        for map in maps.values where map.continent != .northAmerica {  // The Caribbean needs more.
            let whole = MapCamera(map).scale(in: views[0])
            let labels = MapLabel.place(on: map, wholeScale: whole, measure: style.measure)
            let early = labels.values.filter { $0.minScale <= whole * 4 }.count
            XCTAssertGreaterThanOrEqual(early * 10, labels.count * 9, map.continent.rawValue)
        }
    }

    func testLongNamesAreSplitInTheMiddle() {
        XCTAssertEqual(MapLabel.wrapped("France"), ["France"])
        XCTAssertEqual(MapLabel.wrapped("Liechtenstein"), ["Liechtenstein"])
        XCTAssertEqual(MapLabel.wrapped("United Kingdom"), ["United", "Kingdom"])
        XCTAssertEqual(MapLabel.wrapped("Saint Vincent and the Grenadines"), ["Saint Vincent and", "the Grenadines"])
        XCTAssertEqual(MapLabel.wrapped("Guam (US)"), ["Guam (US)"])
        let niue = Country.territories.first { $0.code == "nu" }!
        XCTAssertEqual(MapLabel.wrapped(niue.fullName), ["Niue", "(New\u{00A0}Zealand)"])
    }

    // MARK: - Moving

    func testMovingKeepsACloserZoom() {
        let europe = maps[.europe]!, view = views[0]
        let whole = MapCamera(europe)
        let slovenia = europe.shapes["si"]!
        XCTAssertEqual(whole.moved(to: slovenia, on: europe, in: view),
                       MapCamera(framing: slovenia, on: europe, in: view))
        let close = MapCamera(europe.bounds, zoom: 7, center: europe.shapes["hr"]!.dot)
        XCTAssertEqual(close.moved(to: slovenia, on: europe, in: view).zoom, 7)
        // Unless the country wouldn't fit.
        let france = europe.shapes["fr"]!
        let moved = close.moved(to: france, on: europe, in: view)
        XCTAssertLessThan(moved.zoom, 7)
        XCTAssertTrue(moved.visibleRect(in: view).contains(france.focus))
    }

    // MARK: - Choosing

    func testSelecting() {
        let model = MapExploreModel()
        let map = maps[.southAmerica]!
        model.open(map)
        XCTAssertEqual(model.map?.continent, .southAmerica)
        XCTAssertNil(model.selected)
        model.select(map.places[0])
        model.select(map.places[0])
        XCTAssertEqual(model.selected, map.places[0])
        XCTAssertEqual(model.selectionNumber, 2, "a second tap moves back to the country")
        model.select(nil)
        XCTAssertNil(model.selected)
        XCTAssertNotNil(model.map)
        model.close()
        XCTAssertNil(model.map)
    }

    // MARK: - The card

    /// On a 375 point iPhone, the card under the map leaves this much beside the flag:
    /// the screen without its margins (40), the card's (28), the flag (72) and the gap (14).
    private static let cardTextWidth: CGFloat = 375 - 40 - 28 - 72 - 14

    func testTheCardsWordsFitASmallIPhone() {
        let regular = UITraitCollection(preferredContentSizeCategory: .large)
        let caption = UIFont.preferredFont(forTextStyle: .caption1, compatibleWith: regular)
        let title = UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .title3, compatibleWith: regular).pointSize)
        for country in Country.all + Country.territories {
            // The name shrinks to 0.6 at most, and the remark has two lines.
            let name = (country.fullName as NSString).size(withAttributes: [.font: title]).width
            XCTAssertLessThanOrEqual(name * 0.6, Self.cardTextWidth, country.fullName)
            for remark in [country.territory?.status, country.capital?.note].compactMap({ $0 }) {
                let height = (remark as NSString).boundingRect(
                    with: CGSize(width: Self.cardTextWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: caption], context: nil
                ).height
                XCTAssertLessThan(height, caption.lineHeight * 2.5, "\(country.name): \(remark)")
            }
        }
    }
}
