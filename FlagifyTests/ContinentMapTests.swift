import XCTest
@testable import Flagify

/// Checks the bundled outlines and the map arithmetic.
final class ContinentMapTests: XCTestCase {

    private static let maps = ContinentMap.loadAll()
    private var maps: [Continent: ContinentMap] { Self.maps }

    // MARK: - Data

    func testEveryCountryIsOnExactlyOneContinent() {
        XCTAssertEqual(maps.count, Continent.allCases.count)
        let codes = maps.values.flatMap { $0.countries.map(\.code) }
        XCTAssertEqual(codes.sorted(), Country.all.map(\.code).sorted())
    }

    func testContinentLookupAgreesWithTheMaps() {
        XCTAssertEqual(Continent.byCountryCode.count, Country.all.count)
        for (continent, map) in maps {
            for country in map.countries {
                XCTAssertEqual(Continent.byCountryCode[country.code], continent, country.name)
            }
        }
    }

    func testContinentSizes() {
        let counts = maps.mapValues(\.countries.count)
        XCTAssertEqual(counts, [
            .africa: 54, .asia: 49, .europe: 45, .northAmerica: 23, .oceania: 14, .southAmerica: 12
        ])
    }

    func testEveryCountryCanBeSeenOnItsMap() {
        for map in maps.values {
            let frame = CGRect(origin: .zero, size: map.size)
            for (code, shape) in map.shapes {
                XCTAssertFalse(shape.path.isEmpty, "\(code) has no outline")
                XCTAssertTrue(frame.contains(shape.dot), "\(code) is off the map")
                if shape.isSpeck {
                    XCTAssertNotNil(shape.halo, "\(code) is a speck with nothing marking it")
                    XCTAssertNotNil(shape.closeUp, "\(code) is a speck without a close-up")
                }
                if let closeUp = shape.closeUp {
                    XCTAssertFalse(closeUp.country.isEmpty, "\(code) has an empty close-up")
                }
            }
        }
    }

    func testDotsAreInsideTheirCountries() {
        // Specks are only a few units across, so rounding can push their dot outside.
        for map in maps.values {
            for (code, shape) in map.shapes where !shape.isSpeck {
                // Half a unit off the grid that every outline point is on: CGPath can get the
                // answer wrong when the point is exactly level with a corner.
                let point = CGPoint(x: shape.dot.x + 0.5, y: shape.dot.y + 0.5)
                XCTAssertTrue(shape.path.contains(point, eoFill: true), "\(code)'s dot is outside it")
            }
        }
    }

    func testNeighboursAreWhereTheyShouldBe() {
        // North is up and east is right.
        let africa = maps[.africa]!.shapes
        XCTAssertLessThan(africa["eg"]!.dot.y, africa["za"]!.dot.y)
        XCTAssertLessThan(africa["sn"]!.dot.x, africa["so"]!.dot.x)
        // Fiji and Samoa are on either side of the 180° line, but close together.
        let oceania = maps[.oceania]!.shapes
        XCTAssertLessThan(oceania["fj"]!.dot.x, oceania["ws"]!.dot.x)
        XCTAssertLessThan(oceania["ws"]!.dot.x - oceania["fj"]!.dot.x, 1_500)
    }

    // MARK: - Camera

    private let mapSize = CGSize(width: 10_000, height: 8_000)
    private let view = CGSize(width: 300, height: 400)

    func testCameraStartsWithTheWholeMapCentred() {
        let transform = MapCamera(mapSize: mapSize).transform(in: view)
        assertEqual(CGPoint(x: 5_000, y: 4_000).applying(transform), CGPoint(x: 150, y: 200))
        assertEqual(CGPoint(x: 0, y: 4_000).applying(transform), CGPoint(x: 0, y: 200))
    }

    func testZoomKeepsTheAnchorInPlace() {
        let camera = MapCamera(mapSize: mapSize)
        let anchor = CGPoint(x: 120, y: 210)
        let mapPoint = anchor.applying(camera.transform(in: view).inverted())
        let zoomed = camera.zoomed(by: 4, around: anchor, in: view)
        XCTAssertEqual(zoomed.zoom, 4)
        assertEqual(mapPoint.applying(zoomed.transform(in: view)), anchor)
    }

    func testZoomAndPanStayInBounds() {
        let camera = MapCamera(mapSize: mapSize)
        let anchor = CGPoint(x: 150, y: 200)
        XCTAssertEqual(camera.zoomed(by: 0.2, around: anchor, in: view).zoom, 1)
        XCTAssertEqual(camera.zoomed(by: 100, around: anchor, in: view).zoom, MapCamera.maxZoom)
        // Fully zoomed out, there is nowhere to pan to.
        XCTAssertEqual(camera.panned(by: CGSize(width: 90, height: 90), in: view), camera)
        // Zoomed in, the middle of the view never leaves the map.
        let far = camera.zoomed(by: 2, around: anchor, in: view)
            .panned(by: CGSize(width: -9_999, height: 9_999), in: view)
        assertEqual(far.center, CGPoint(x: 7_500, y: 2_000))
    }

    // MARK: - Glow

    func testPulseSpreadsAndFadesThenRepeats() {
        let start = TargetPulse(at: 0)
        let middle = TargetPulse(at: TargetPulse.period / 2)
        let end = TargetPulse(at: TargetPulse.period * 0.99)
        XCTAssertLessThan(start.spread, middle.spread)
        XCTAssertLessThan(middle.spread, end.spread)
        XCTAssertGreaterThan(start.strength, middle.strength)
        XCTAssertLessThan(end.strength, 0.02, "it should fade out before starting again")
        XCTAssertGreaterThan(middle.lift, 0.99)
        let later = TargetPulse(at: TargetPulse.period * 3.5)
        XCTAssertEqual(later.spread, middle.spread, accuracy: 0.001)
        XCTAssertEqual(later.lift, middle.lift, accuracy: 0.001)
    }

    func testReduceMotionStillHasAGlow() {
        XCTAssertGreaterThan(TargetPulse.still.spread, 0.3)
        XCTAssertGreaterThan(TargetPulse.still.strength, 0.5)
        XCTAssertEqual(TargetPulse.still.lift, 0)
    }

    // MARK: - Close-up placement

    func testCloseUpAvoidsTheTargetAndOtherCountries() {
        let size = CGSize(width: 340, height: 320)
        // The target is top left and the bottom right corner is crowded.
        let crowd = (0..<5).map { CGPoint(x: 280 + CGFloat($0) * 4, y: 260) }
        let frame = ContinentMapView.closeUpFrame(in: size, target: CGPoint(x: 40, y: 40), dots: crowd)
        XCTAssertFalse(frame.contains(CGPoint(x: 40, y: 40)))
        XCTAssertFalse(frame.contains(crowd[0]))
        XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame))
    }

    // MARK: - Helper

    private func assertEqual(_ a: CGPoint, _ b: CGPoint, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: 0.001, file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: 0.001, file: file, line: line)
    }
}
