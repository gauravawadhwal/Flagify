import XCTest
@testable import Flagify

/// Checks the bundled outlines and the map arithmetic.
final class ContinentMapTests: XCTestCase {

    private static let maps = ContinentMap.loadAll()
    private var maps: [Continent: ContinentMap] { Self.maps }

    // MARK: - Data

    func testEveryPlaceIsOnExactlyOneContinent() {
        XCTAssertEqual(maps.count, Continent.allCases.count)
        let codes = maps.values.flatMap { $0.places.map(\.code) }
        XCTAssertEqual(codes.sorted(), Country.allPlaces.map(\.code).sorted())
    }

    func testContinentLookupAgreesWithTheMaps() {
        XCTAssertEqual(Continent.byCountryCode.count, Country.allPlaces.count)
        for (continent, map) in maps {
            for country in map.places {
                XCTAssertEqual(Continent.byCountryCode[country.code], continent, country.name)
            }
        }
    }

    func testContinentSizes() {
        XCTAssertEqual(maps.mapValues(\.countryCount), [
            .africa: 54, .asia: 49, .europe: 45, .northAmerica: 23, .oceania: 14, .southAmerica: 12
        ])
        XCTAssertEqual(maps.mapValues(\.territoryCount), [
            .africa: 6, .asia: 4, .europe: 6, .northAmerica: 20, .oceania: 11, .southAmerica: 2
        ])
    }

    func testEveryCountryCanBeSeenOnItsMap() {
        for map in maps.values {
            let frame = CGRect(origin: .zero, size: map.size)
            for (code, shape) in map.shapes {
                XCTAssertFalse(shape.path.isEmpty, "\(code) has no outline")
                XCTAssertTrue(frame.contains(shape.dot), "\(code) is off the map")
                XCTAssertTrue(frame.insetBy(dx: -1, dy: -1).contains(shape.focus), "\(code)'s focus is off the map")
                if shape.size < 120 {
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
            for (code, shape) in map.shapes where shape.size >= 120 {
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

    private let bounds = MapBounds(frame: CGRect(x: 0, y: 0, width: 10_000, height: 8_000), maxZoom: 8)
    private let view = CGSize(width: 300, height: 400)

    func testCameraStartsWithTheWholeMapCentred() {
        let transform = MapCamera(bounds).transform(in: view)
        assertEqual(CGPoint(x: 5_000, y: 4_000).applying(transform), CGPoint(x: 150, y: 200))
        assertEqual(CGPoint(x: 0, y: 4_000).applying(transform), CGPoint(x: 0, y: 200))
    }

    func testZoomKeepsTheAnchorInPlace() {
        let camera = MapCamera(bounds)
        let anchor = CGPoint(x: 120, y: 210)
        let mapPoint = anchor.applying(camera.transform(in: view).inverted())
        let zoomed = camera.zoomed(by: 4, around: anchor, in: view)
        XCTAssertEqual(zoomed.zoom, 4)
        assertEqual(mapPoint.applying(zoomed.transform(in: view)), anchor)
    }

    func testZoomAndPanStayInBounds() {
        let camera = MapCamera(bounds)
        let anchor = CGPoint(x: 150, y: 200)
        XCTAssertEqual(camera.zoomed(by: 0.2, around: anchor, in: view).zoom, 1)
        XCTAssertEqual(camera.zoomed(by: 100, around: anchor, in: view).zoom, 8)
        // Fully zoomed out, there is nowhere to pan to.
        XCTAssertEqual(camera.panned(by: CGSize(width: 90, height: 90), in: view), camera)
        // Zoomed in, the middle of the view never leaves the map.
        let far = camera.zoomed(by: 2, around: anchor, in: view)
            .panned(by: CGSize(width: -9_999, height: 9_999), in: view)
        assertEqual(far.center, CGPoint(x: 7_500, y: 2_000))
    }

    func testAMapWithGiveBringsItsEdgeCloserToTheMiddle() {
        var soft = bounds
        soft.give = 0.3
        let corner = CGPoint(x: 9_900, y: 100)
        XCTAssertEqual(MapCamera(soft, zoom: 1, center: corner), MapCamera(soft), "still centred when it all fits")
        assertEqual(MapCamera(bounds, zoom: 2, center: corner).center, CGPoint(x: 7_500, y: 2_000))
        assertEqual(MapCamera(soft, zoom: 2, center: corner).center, CGPoint(x: 8_250, y: 1_400))
        // The middle of the view never leaves the map, however close it gets.
        let outside = MapCamera(soft, zoom: 8, center: CGPoint(x: 12_000, y: -3_000))
        assertEqual(outside.center, CGPoint(x: 10_000, y: 0))
    }

    func testAWiderMapKeepsThePlaceAndItsSize() {
        let wide = MapBounds(frame: CGRect(x: -1_000, y: -500, width: 12_500, height: 9_000), maxZoom: 10)
        let before = MapCamera(bounds, zoom: 4, center: CGPoint(x: 3_000, y: 5_000))
        let after = before.within(wide, in: view)
        XCTAssertEqual(after.zoom, 5, accuracy: 0.001)
        XCTAssertEqual(after.scale(in: view), before.scale(in: view), accuracy: 0.0001)
        assertEqual(after.center, before.center)
        XCTAssertEqual(after.within(wide, in: view), after)
    }

    // MARK: - Moving to a country

    /// Roughly the map's size on an iPhone, an iPhone with the keyboard up, and an iPad.
    private let views = [CGSize(width: 361, height: 380), CGSize(width: 361, height: 200), CGSize(width: 780, height: 700)]

    func testEveryCountryIsFramedWithItsNeighbours() {
        for view in views {
            for map in maps.values {
                for (code, shape) in map.shapes {
                    let camera = MapCamera(framing: shape, on: map, in: view)
                    let visible = camera.visibleRect(in: view)
                    XCTAssertTrue(visible.insetBy(dx: -1, dy: -1).contains(shape.focus), "\(code) is cut off")
                    XCTAssertLessThanOrEqual(camera.zoom, MapCamera.maxFramingZoom, code)
                    let others = map.shapes.filter { $0.key != code && visible.contains($0.value.dot) }
                    XCTAssertGreaterThanOrEqual(others.count, 3, "\(code) has nothing around it")
                    // Big enough to see, or ringed.
                    let isMarked = shape.halo != nil || shape.size * camera.scale(in: view) >= 12
                    XCTAssertTrue(isMarked, "\(code) is hard to see")
                }
            }
        }
    }

    func testSmallCountriesAreFramedCloserThanLargeOnes() {
        let europe = maps[.europe]!, view = views[0]
        func zoom(_ code: String) -> CGFloat {
            MapCamera(framing: europe.shapes[code]!, on: europe, in: view).zoom
        }
        XCTAssertEqual(zoom("ru"), 1)
        XCTAssertGreaterThan(zoom("de"), 1)
        XCTAssertGreaterThan(zoom("si"), zoom("de"))
    }

    func testFlightStartsAndEndsWhereItShould() {
        let from = MapCamera(bounds)
        let to = MapCamera(bounds, zoom: 4, center: CGPoint(x: 3_000, y: 2_000))
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let flight = MapFlight(from: from, to: to, start: start)
        XCTAssertEqual(flight.camera(at: start.addingTimeInterval(-1)), from, "it waits for its start")
        XCTAssertEqual(flight.camera(at: start), from)
        XCTAssertEqual(flight.camera(at: flight.end), to)
        XCTAssertEqual(flight.camera(at: flight.end.addingTimeInterval(1)), to)

        let zooms = stride(from: 0, through: 1, by: 0.05).map {
            flight.camera(at: start.addingTimeInterval(flight.duration * $0)).zoom
        }
        XCTAssertEqual(zooms, zooms.sorted(), "it shouldn't pull back when it starts from the whole map")
    }

    func testLongFlightsPullBackAndShortOnesDoNot() {
        func lowestZoom(to center: CGPoint) -> CGFloat {
            let from = MapCamera(bounds, zoom: 4, center: CGPoint(x: 2_000, y: 2_000))
            let flight = MapFlight(from: from, to: MapCamera(bounds, zoom: 4, center: center), start: .now)
            return stride(from: 0, through: 1, by: 0.05).map {
                flight.camera(at: flight.start.addingTimeInterval(flight.duration * $0)).zoom
            }.min()!
        }
        XCTAssertLessThan(lowestZoom(to: CGPoint(x: 8_000, y: 6_000)), 2)
        XCTAssertEqual(lowestZoom(to: CGPoint(x: 2_500, y: 2_200)), 4, accuracy: 0.001)
    }

    func testCloseUpOnlyHelpsTheSmallestCountriesOnceFramed() {
        let europe = maps[.europe]!, view = views[0]
        func hasCloseUp(_ code: String, _ camera: MapCamera) -> Bool {
            ContinentMapView.closeUp(for: europe.shapes[code]!, camera: camera, in: view) != nil
        }
        for code in ["va", "mc", "sm", "ad", "mt"] {
            XCTAssertTrue(hasCloseUp(code, MapCamera(framing: europe.shapes[code]!, on: europe, in: view)), code)
        }
        XCTAssertFalse(hasCloseUp("me", MapCamera(framing: europe.shapes["me"]!, on: europe, in: view)))
        XCTAssertTrue(hasCloseUp("me", MapCamera(europe)))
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
        // The bottom right corner is the button's, even when it is the emptiest.
        let crowded = [CGPoint(x: 40, y: 40), CGPoint(x: 40, y: 280), CGPoint(x: 300, y: 40)]
        let other = ContinentMapView.closeUpFrame(in: size, target: CGPoint(x: 170, y: 160), dots: crowded)
        XCTAssertFalse(other.contains(CGPoint(x: 300, y: 280)))
    }

    // MARK: - Helper

    private func assertEqual(_ a: CGPoint, _ b: CGPoint, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: 0.001, file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: 0.001, file: file, line: line)
    }
}
