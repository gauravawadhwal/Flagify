import XCTest

struct Outline: Decodable { let dot: [Double]; let focus: [Double]; let size: Double }
struct FileMap: Decodable { let height: Double; let countries: [String: Outline] }

final class Atlas: XCTestCase {
    let app = XCUIApplication()
    static let maps: [String: FileMap] = {
        let url = Bundle(for: Atlas.self).url(forResource: "MapShapes", withExtension: "json")!
        return try! JSONDecoder().decode([String: FileMap].self, from: Data(contentsOf: url))
    }()
    var world: FileMap!
    var map: XCUIElement { app.descendants(matching: .any)["continentMap"].firstMatch }
    var viewButton: XCUIElement { app.buttons["mapViewButton"] }
    var card: XCUIElement { app.descendants(matching: .any)["countryCard"].firstMatch }

    func open(_ continent: String, first: String = "", picker: Bool = false) {
        continueAfterFailure = true
        world = Self.maps[continent]!
        app.launchEnvironment["DEMO_FIRST"] = first
        app.launch()
        app.tabBars.buttons["Map"].tap()
        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", continent + ",")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 20))
        sleep(2)
        if picker { shot("picker") }
        tile.tap()
        XCTAssertTrue(map.waitForExistence(timeout: 10))
        sleep(2)
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func tap(_ code: String) {
        let f = map.frame, base = min(f.width / 10_000, f.height / world.height)
        let d = world.countries[code]!.dot
        map.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: f.width / 2 + (d[0] - 5_000) * base, dy: f.height / 2 + (d[1] - world.height / 2) * base)).tap()
        usleep(2_300_000)
    }
    func expect(_ name: String) { XCTAssertTrue(card.exists && card.label.hasPrefix(name), card.exists ? card.label : "none") }
    func out() { if viewButton.exists, viewButton.label == "Show the whole continent" { viewButton.tap(); sleep(2) } }
    func hard() {
        app.buttons["difficultyButton"].firstMatch.tap(); sleep(1)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hard'")).firstMatch.tap(); sleep(1)
    }

    func testBrazil() { open("South America"); tap("br"); expect("Brazil"); shot("sa-0-br") }
    func testGuiana() {
        open("South America"); tap("gf"); expect("French Guiana (France)"); shot("sa-1-gf")
        card.tap(); sleep(2); shot("sa-2-flag"); app.buttons["Done"].tap(); sleep(1); out(); tap("fk"); shot("sa-3-fk")
    }
    func testRest() {
        open("Africa"); shot("af-0"); tap("eh"); expect("Western Sahara (disputed)"); shot("af-1-eh")
        open("Asia"); tap("hk"); expect("Hong Kong (China)"); shot("as-1-hk")
        open("Europe"); shot("eu-0"); tap("gg"); shot("eu-1-gg")
        open("Oceania"); shot("oc-0"); tap("pf"); expect("French Polynesia (France)"); shot("oc-1-pf")
    }
    func testAmerica() {
        open("North America"); shot("na-0"); tap("gl"); expect("Greenland (Denmark)"); shot("na-1-gl"); out()
        tap("ai"); shot("na-2-ai")
        for i in 0..<3 { map.pinch(withScale: 2.4, velocity: 2); sleep(1); shot("na-3-pinch\(i)") }
    }

    func testQuiz() {
        open("South America", first: "gf,fk,gy")
        app.buttons["playButton"].tap(); sleep(3); shot("q-0")
        app.buttons["right"].firstMatch.tap(); usleep(500_000); shot("q-1-right")
        sleep(3); shot("q-2"); app.buttons["wrong"].firstMatch.tap(); sleep(1); shot("q-3-wrong")
        open("North America", first: "sx,vi")
        app.buttons["playButton"].tap(); sleep(3); shot("q-4-sx"); app.buttons["wrong"].firstMatch.tap(); sleep(1); shot("q-5-sx-wrong")
        open("Africa", first: "eh")
        app.buttons["playButton"].tap(); sleep(3); app.buttons["right"].firstMatch.tap(); usleep(500_000); shot("q-6-eh")
        open("South America", first: "gf"); hard()
        app.buttons["playButton"].tap(); sleep(3); shot("q-7-hard")
        app.textFields["countryField"].typeText("french guiana\n"); usleep(500_000); shot("q-8-hard-right")
    }

    func testSmall() {
        open("South America", first: "vg", picker: true); tap("gf"); expect("French Guiana (France)"); shot("s-1-gf")
        open("North America", first: "vg"); tap("cw"); shot("s-2-cw"); app.buttons["playButton"].tap(); sleep(3); shot("s-3-quiz")
        app.buttons["right"].firstMatch.tap(); usleep(500_000); shot("s-4-right")
        open("North America", first: "sx"); hard(); app.buttons["playButton"].tap(); sleep(3); shot("s-5-hard")
    }
}
