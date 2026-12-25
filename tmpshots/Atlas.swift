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
    var slow = 1.0
    var map: XCUIElement { app.descendants(matching: .any)["continentMap"].firstMatch }
    var viewButton: XCUIElement { app.buttons["mapViewButton"] }
    var card: XCUIElement { app.buttons["countryCard"] }

    func open(_ continent: String, level: String = "Normal", demo: String = "") {
        continueAfterFailure = true
        world = Self.maps[continent]!
        app.launchEnvironment["DEMO"] = demo
        app.launchEnvironment["DEMO_SLOW"] = "\(slow)"
        app.launch()
        app.buttons["Map"].tap()
        app.buttons[level].tap()
        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", continent + ",")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 20))
        sleep(2)
        if demo == "picker" { shot("picker") }
        tile.tap()
        XCTAssertTrue(map.waitForExistence(timeout: 10))
        sleep(1)
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    /// Taps a country's dot. With `from`, the map is at 3x on that (small) country; otherwise it shows everything.
    func tap(_ code: String, from: String? = nil, dx: Double = 0) {
        let f = map.frame, base = min(f.width / 10_000, f.height / world.height)
        var zoom = 1.0, cx = 5_000.0, cy = world.height / 2
        if let from { let r = world.countries[from]!.focus; zoom = 3; cx = (r[0] + r[2]) / 2; cy = (r[1] + r[3]) / 2 }
        let d = world.countries[code]!.dot
        let x = f.width / 2 + (d[0] - cx) * base * zoom + dx, y = f.height / 2 + (d[1] - cy) * base * zoom
        map.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).tap()
    }

    func wait(_ s: Double = 2.2) { usleep(UInt32(s * slow * 1_000_000)) }
    func expect(_ name: String) { XCTAssertEqual(card.exists ? card.label : "none", name) }
    func out() { if viewButton.label == "Show the whole continent" { viewButton.tap(); wait() } }

    func testTour() {
        open("Europe", demo: "picker"); shot("eu-0")
        tap("fr"); wait(); expect("France"); shot("eu-1-france"); out()
        tap("si"); wait(); expect("Slovenia"); shot("eu-2-slovenia")
        tap("at", from: "si"); wait(); expect("Austria"); shot("eu-3-austria"); out()
        tap("va", dx: 4); wait(); expect("Vatican City"); shot("eu-4-vatican"); out()
        tap("mt", dx: 9); wait(); expect("Malta"); shot("eu-5-malta")
        card.tap(); sleep(2); shot("eu-6-flag"); app.buttons["Done"].tap(); sleep(1)
        map.pinch(withScale: 2, velocity: 2); sleep(1); shot("eu-7-pinched"); expect("Malta")
        map.swipeDown(); sleep(1); shot("eu-8-dragged")
        map.doubleTap(); sleep(2); shot("eu-9-doubletap"); expect("Malta")
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.45)).tap(); sleep(1)
        expect("none"); shot("eu-10-sea")
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).doubleTap(); sleep(2); shot("eu-11-zoomed")
        out()
        app.descendants(matching: .any)["namesButton"].firstMatch.tap(); sleep(1); shot("eu-12-hidden")
        tap("ro"); wait(); expect("Romania"); shot("eu-13-hidden-romania")
        app.buttons["Easy"].tap(); sleep(1); shot("eu-14-easy")
        app.buttons["playButton"].tap(); sleep(3); shot("eu-15-quiz")
        app.buttons["Europe"].tap(); sleep(2); shot("eu-16-back"); expect("Romania")
        app.buttons["Speak"].tap(); sleep(1); app.buttons["Map"].tap(); sleep(1); shot("eu-17-tabs"); expect("Romania")
        app.buttons["Europe"].tap(); sleep(1); XCTAssertTrue(app.staticTexts["Pick a continent"].exists)
    }

    func testOthers() {
        open("North America"); shot("na-0"); tap("lc"); wait(); shot("na-1-caribbean")
        map.pinch(withScale: 2.5, velocity: 2); sleep(1); shot("na-2-closer")
        open("Africa"); shot("af-0"); tap("rw"); wait(); expect("Rwanda"); shot("af-1-rwanda")
        open("Asia"); shot("as-0"); tap("kw"); wait(); shot("as-1-kuwait")
        open("Oceania"); shot("oc-0"); tap("ki"); wait(); expect("Kiribati"); shot("oc-1-kiribati")
        open("South America"); shot("sa-0"); tap("cl"); wait(); expect("Chile"); shot("sa-1-chile")
    }

    func testShort() {
        open("Europe"); shot("0"); tap("si"); wait(); expect("Slovenia"); shot("1-slovenia")
        tap("at", from: "si"); wait(); expect("Austria"); shot("2-austria")
        open("Africa"); shot("3-africa")
    }

    func testSummary() {
        open("South America")
        app.buttons["playButton"].tap(); sleep(2)
        for i in 0..<13 {
            app.buttons[i == 0 ? "wrong" : "right"].firstMatch.tap()
            if i == 0 { app.buttons["Next"].tap() }
            usleep(1_700_000)
        }
        sleep(1); shot("summary")
        app.buttons["Explore the map"].tap(); sleep(1)
        XCTAssertTrue(app.buttons["playButton"].exists); shot("summary-explore")
    }

    /// Without a launch argument for the setting, which would win over what the button saves.
    func testNames() {
        let names = app.descendants(matching: .any)["namesButton"].firstMatch
        open("Europe"); shot("n0-on")
        names.tap(); sleep(1); shot("n1-off")
        tap("ro"); wait(); expect("Romania"); shot("n2-off-romania"); out()
        app.buttons["Easy"].tap(); sleep(1); shot("n3-off-easy")
        open("Asia"); shot("n4-off-after-relaunch")
        names.tap(); sleep(1); shot("n5-on")
    }

    func testClip() {
        slow = 8
        open("Europe")
        sleep(6)
        tap("fr"); wait(2.1)
        viewButton.tap(); wait(1.4)
        tap("si"); wait(2.1)
        tap("at", from: "si"); wait(2.1)
        viewButton.tap(); wait(1.4)
        tap("va"); wait(2.4)
        viewButton.tap(); wait(1.6)
    }
}
