import XCTest

final class MapScreens: XCTestCase {
    let app = XCUIApplication()
    var map: XCUIElement { app.descendants(matching: .any)["continentMap"].firstMatch }
    var viewButton: XCUIElement { app.buttons["mapViewButton"] }

    func open(_ continent: String, _ codes: String, level: String = "Normal") {
        continueAfterFailure = true
        app.launchEnvironment["DEMO_QUEUE"] = codes
        app.launch()
        app.buttons["Map"].tap()
        app.buttons[level].tap()
        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", continent + ",")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 15))
        sleep(2)
        tile.tap()
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func tour(_ continent: String, _ codes: String) {
        open(continent, codes)
        for code in codes.split(separator: ",") {
            usleep(2_600_000)
            shot("tour-\(code)")
            app.buttons["right"].tap()
            sleep(1)
        }
    }

    func testSlow() {
        app.launchEnvironment["DEMO_SLOW"] = "8"
        open("Europe", "pt,hu,no,va,ie")
        for wait in [14, 19, 21, 21] { sleep(UInt32(wait)); app.buttons["right"].tap() }
        sleep(24)
    }
    func testTour1() { tour("Europe", "pt,lu,va") }
    func testTour3() { tour("Asia", "lb,bt,jp") }
    func testTour4() { tour("North America", "kn,cr") }
    func testTour5() { tour("Africa", "rw,ng") }

    func testGestures() {
        open("Europe", "hu,ch,ie")
        shot("g0-start")
        sleep(3); shot("g1-country")
        XCTAssertEqual(viewButton.label, "Show the whole continent")
        viewButton.tap(); sleep(2); shot("g2-whole")
        XCTAssertEqual(viewButton.label, "Go to the lit-up country")
        viewButton.tap(); sleep(2); shot("g3-back")
        XCTAssertEqual(viewButton.label, "Show the whole continent")
        map.pinch(withScale: 2, velocity: 2); sleep(1); shot("g4-pinched")
        XCTAssertEqual(viewButton.label, "Go to the lit-up country")
        map.swipeLeft(); sleep(1); shot("g5-panned")
        viewButton.tap(); sleep(2); shot("g6-back")
        map.doubleTap(); sleep(2); shot("g7-doubletap-whole")
        XCTAssertEqual(viewButton.label, "Go to the lit-up country")
        map.doubleTap(); sleep(2); shot("g8-doubletap-country")
        XCTAssertEqual(viewButton.label, "Show the whole continent")
        app.buttons["wrong"].firstMatch.tap(); sleep(1); shot("g9-wrong")
        map.swipeRight(); sleep(1)
        app.buttons["Next"].tap(); sleep(2); shot("g10-next")
        XCTAssertEqual(viewButton.label, "Show the whole continent")
        app.buttons["Speak"].tap(); sleep(1); app.buttons["Map"].tap(); sleep(1); shot("g11-back-from-speak")
    }

    func testHard() {
        open("South America", "uy,ec,br", level: "Hard")
        let c = app.keyboards.buttons["Continue"]
        if c.waitForExistence(timeout: 3) { c.tap() }
        sleep(2); shot("h1-keyboard")
        app.typeText("Uruguay\n"); sleep(4); shot("h2-next")
        map.tap(); sleep(2); shot("h3-keyboard-away")
    }
}
