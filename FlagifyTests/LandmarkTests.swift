import UIKit
import XCTest
@testable import Flagify

/// Tests for landmarks in Atlas mode: the list, their shapes, what a tap means, and the game.
@MainActor
final class LandmarkTests: XCTestCase {

    private static let maps = ContinentMap.loadAll()
    private var maps: [Continent: ContinentMap] { Self.maps }

    private func landmark(_ id: String) -> Landmark { Landmark.byID[id]! }

    // MARK: - The list

    func testEveryLandmarkIsOnAMap() {
        XCTAssertEqual(Set(Landmark.all.map(\.name)).count, Landmark.all.count, "Two landmarks share a name")
        var drawn: Set<Landmark> = []
        for continent in Continent.allCases { drawn.formUnion(LandmarkMap.all[continent]!.landmarks) }
        XCTAssertEqual(drawn, Set(Landmark.all), "rebuild Landmarks.json")
        for landmark in Landmark.all {
            XCTAssertLessThanOrEqual(landmark.fact.count, 72, "\(landmark.name) won't fit the card")
            if let whole = landmark.partOf { XCTAssertNotNil(Landmark.byID[whole], whole) }
        }
    }

    func testRoundsAreBigEnough() {
        for continent in Continent.allCases {
            let easy = LandmarkQuestion.pool(on: continent, difficulty: .easy)
            let all = LandmarkQuestion.pool(on: continent, difficulty: .normal)
            XCTAssertGreaterThanOrEqual(easy.count, 7, continent.rawValue)
            XCTAssertLessThan(easy.count, all.count)
            XCTAssertLessThanOrEqual(all.count, 36, "only the important ones")
            XCTAssertEqual(LandmarkQuestion.pool(on: continent, difficulty: .hard), all)
        }
    }

    func testWordsForTheCard() {
        XCTAssertEqual(landmark("alps").nameInSentence, "the Alps")
        XCTAssertEqual(landmark("lake-chad").nameInSentence, "Lake Chad")
        XCTAssertEqual(landmark("hudson-bay").nameInSentence, "Hudson Bay")
        XCTAssertEqual(landmark("bay-of-bengal").nameInSentence, "the Bay of Bengal")
        XCTAssertEqual(landmark("persian-gulf").typeName, "Gulf")
        XCTAssertEqual(landmark("caspian-sea").typeName, "Lake")
        XCTAssertEqual(landmark("red-sea").typeName, "Sea")
    }

    // MARK: - Shapes

    func testShapesAreOnTheMap() {
        for (continent, map) in LandmarkMap.all {
            let frame = map.frame.insetBy(dx: -1, dy: -1)
            XCTAssertTrue(map.frame.contains(maps[continent]!.bounds.frame), "every country is on it too")
            for shape in map.shapes {
                let name = "\(shape.landmark.name) in \(continent.rawValue)"
                XCTAssertTrue(frame.contains(shape.focus), name)
                XCTAssertFalse(shape.spots.isEmpty, name)
                XCTAssertEqual(shape.lines.isEmpty, shape.landmark.kind != .river, name)
                XCTAssertEqual(shape.texture.isEmpty, shape.landmark.kind.isWater, name)
                if shape.landmark.kind != .river { XCTAssertFalse(shape.area.isEmpty, name) }
            }
        }
    }

    /// Catches a river that lost a part, or a range that was matched to the wrong place.
    func testLandmarksCrossTheRightCountries() {
        let expected: [(String, Continent, [String])] = [
            ("nile", .africa, ["ug", "ss", "sd", "eg"]), ("niger", .africa, ["gn", "ml", "ne", "ng"]),
            ("zambezi", .africa, ["zm", "mz"]), ("danube", .europe, ["de", "at", "hu", "rs", "ro"]),
            ("rhine", .europe, ["de", "nl"]), ("dnieper", .europe, ["ru", "by", "ua"]),
            ("euphrates", .asia, ["tr", "sy", "iq"]), ("tigris", .asia, ["tr", "iq"]),
            ("mekong", .asia, ["cn", "la", "kh", "vn"]), ("ganges", .asia, ["in", "bd"]),
            ("columbia", .northAmerica, ["ca", "us"]), ("yukon", .northAmerica, ["ca", "us"]),
            ("amazon", .southAmerica, ["pe", "br"]), ("parana", .southAmerica, ["br", "ar"]),
            ("paraguay", .southAmerica, ["br", "py"])
        ]
        for (id, continent, codes) in expected {
            let points = LandmarkMap.all[continent]![landmark(id)]!.lines.flatMap { $0 }
            for code in codes {
                let country = maps[continent]!.shapes[code]!
                XCTAssertTrue(points.contains(where: country.contains), "\(id) isn't in \(code)")
            }
        }
        let areas: [(String, Continent, String)] = [
            ("alps", .europe, "ch"), ("pyrenees", .europe, "ad"), ("apennines", .europe, "it"),
            ("himalayas", .asia, "np"), ("andes", .southAmerica, "cl"), ("kalahari", .africa, "bw"),
            ("namib", .africa, "na"), ("drakensberg", .africa, "ls"), ("sierra-nevada", .northAmerica, "us")
        ]
        for (id, continent, code) in areas {
            let shape = LandmarkMap.all[continent]![landmark(id)]!, country = maps[continent]!.shapes[code]!
            let points = shape.texture + shape.spots
            XCTAssertTrue(points.contains(where: country.contains) || shape.contains(country.dot), "\(id) isn't in \(code)")
        }
    }

    // MARK: - Taps

    func testEveryLandmarkCanBeTapped() {
        for (continent, map) in LandmarkMap.all {
            // Zoomed in a little, as after a tap on it.
            let scale = MapCamera(map.bounds(on: maps[continent]!)).scale(in: CGSize(width: 353, height: 450)) * 3
            for shape in map.shapes {
                // Somewhere on it, that is: a river can cross the middle of a mountain range.
                let points = shape.spots + shape.texture + shape.lines.flatMap { $0 }
                let isHit = points.contains {
                    map.landmark(at: $0, scale: scale, isLand: maps[continent]!.isLand(at: $0)) == shape.landmark
                }
                XCTAssertTrue(isHit, "\(shape.landmark.name) in \(continent.rawValue)")
            }
        }
    }

    func testTapsMeanTheSmallestThingThere() {
        let map = LandmarkMap.all[.europe]!, europe = maps[.europe]!
        let scale = MapCamera(europe).scale(in: CGSize(width: 353, height: 450))
        func tap(_ point: CGPoint) -> String? {
            map.landmark(at: point, scale: scale, isLand: europe.isLand(at: point))?.id
        }
        XCTAssertEqual(tap(map[landmark("adriatic-sea")]!.spots[0]), "adriatic-sea", "not the whole Mediterranean")
        XCTAssertEqual(tap(map[landmark("seine")]!.spots[0]), "seine")
        XCTAssertNil(tap(europe.shapes["pl"]!.dot), "nothing there")
    }

    // MARK: - Names

    func testNamesNeverOverlap() {
        for (continent, map) in LandmarkMap.all {
            let continentMap = maps[continent]!
            let whole = MapCamera(map.bounds(on: continentMap)).scale(in: CGSize(width: 353, height: 450))
            let labels = map.placeLabels(wholeScale: whole) { lines, _ in measure(lines) }
            XCTAssertEqual(labels.count, map.shapes.count)
            let countries = map.placeCountries(on: continentMap, around: Array(labels.values), wholeScale: whole, measure: measure)
            XCTAssertEqual(countries.count, continentMap.places.count)
            let most = whole * map.bounds(on: continentMap).maxZoom
            XCTAssertEqual(countries.filter { $0.value.minScale > most }.keys.sorted(), [], "never named in \(continent.rawValue)")
            for step in 0...20 {
                let scale = whole * pow(continentMap.maxZoom, CGFloat(step) / 20)
                let transform = CGAffineTransform(scaleX: scale, y: scale)
                let shown = labels.filter { $0.value.minScale <= scale }
                    .map { (id: $0.key, frame: $0.value.frame(transform).insetBy(dx: 0.1, dy: 0.1)) }
                let shownCountries = countries.filter { $0.value.minScale <= scale }
                    .map { (id: $0.key, frame: $0.value.frame(transform).insetBy(dx: 0.1, dy: 0.1)) }
                if step == 0 { XCTAssertTrue(shownCountries.isEmpty, "the landmarks come first") }
                if step == 0 { XCTAssertGreaterThanOrEqual(shown.count, 7, continent.rawValue) }
                if step == 20 { XCTAssertGreaterThanOrEqual(shown.count, labels.count - 1, continent.rawValue) }
                let all = shown + shownCountries
                for (index, label) in all.enumerated() {
                    for other in all[..<index] {
                        XCTAssertFalse(label.frame.intersects(other.frame), "\(label.id) is on \(other.id)")
                    }
                }
            }
        }
    }

    // MARK: - Countries around the lit-up landmark

    private func measure(_ lines: [String]) -> CGSize {
        CGSize(width: 6 * (lines.map(\.count).max() ?? 0) + 4, height: 13 * lines.count)
    }

    func testCountriesNeverHideTheLandmarkOrEachOther() {
        for view in [CGSize(width: 362, height: 452), CGSize(width: 335, height: 270)] {
            let edge = CGRect(origin: .zero, size: view), buttons = CountryHints.buttons(in: view)
            for (continent, landmarks) in LandmarkMap.all {
                let map = maps[continent]!
                for shape in landmarks.shapes {
                    let camera = MapCamera(framing: shape.focus, within: landmarks.bounds(on: map), in: view)
                    let labels = CountryHints.place(around: shape, on: map, camera: camera, in: view, clearOf: buttons,
                                                    measure: measure).map(\.label)
                    let name = "\(shape.landmark.name) in \(continent.rawValue)"
                    XCTAssertLessThanOrEqual(labels.count, CountryHints.limit, name)
                    // Around the Great Australian Bight there is only Australia, which would give it away.
                    if view.height > 300, shape.landmark.id != "great-australian-bight" {
                        XCTAssertFalse(labels.isEmpty, "\(name) has no country near it")
                    }

                    // Here, and after zooming in.
                    for zoom in [1, 2.5] as [CGFloat] {
                        let scale = camera.scale(in: view) * zoom
                        let transform = CGAffineTransform(scaleX: scale, y: scale)
                        let frames = labels.map { $0.frame(transform).insetBy(dx: 0.1, dy: 0.1) }
                        for (index, frame) in frames.enumerated() {
                            XCTAssertFalse(frames[..<index].contains { $0.intersects(frame) }, "names overlap by \(name)")
                            if !shape.landmark.kind.isSea {
                                let covered = shape.outline(every: 8 / scale).contains { frame.contains($0.applying(transform)) }
                                XCTAssertFalse(covered, "\(labels[index].lines) is on \(name)")
                            }
                        }
                    }
                    for label in labels {
                        let frame = label.frame(camera.transform(in: view))
                        XCTAssertTrue(edge.contains(frame), "\(label.lines) is cut off by \(name)")
                        XCTAssertFalse(buttons.contains { $0.intersects(frame) }, "\(label.lines) is under a button by \(name)")
                    }
                }
            }
        }
    }

    /// Zooming in on the map has to bring out every country, or its name stays a riddle.
    func testZoomingInNamesTheOtherCountries() {
        let view = CGSize(width: 335, height: 270)  // The smallest iPhone, which needs the most zoom.
        for (continent, landmarks) in LandmarkMap.all {
            let map = maps[continent]!, bounds = landmarks.bounds(on: map)
            for shape in landmarks.shapes {
                let camera = MapCamera(framing: shape.focus, within: bounds, in: view), rest = camera.scale(in: view)
                let near = CountryHints.place(around: shape, on: map, camera: camera, in: view,
                                              clearOf: CountryHints.buttons(in: view), measure: measure)
                let others = CountryHints.others(than: near, around: shape, on: map, camera: camera, in: view, measure: measure)
                let name = "\(shape.landmark.name) in \(continent.rawValue)"
                let secret = map.places.filter { CountryHints.givesAway($0, shape.landmark) }
                XCTAssertEqual(near.count + others.count + secret.count, map.places.count, name)
                XCTAssertTrue(others.allSatisfy { $0.label.minScale > rest * 1.05 }, "too much at once by \(name)")
                let most = MapCamera(bounds).scale(in: view) * bounds.maxZoom
                XCTAssertTrue(others.allSatisfy { $0.label.minScale <= most }, "a country is never named by \(name)")
                for step in [1.5, 4] as [CGFloat] {
                    let transform = CGAffineTransform(scaleX: rest * step, y: rest * step)
                    let frames = (near + others).map(\.label).filter { $0.minScale <= rest * step }
                        .map { $0.frame(transform).insetBy(dx: 0.1, dy: 0.1) }
                    for (index, frame) in frames.enumerated() {
                        XCTAssertFalse(frames[..<index].contains { $0.intersects(frame) }, "names overlap by \(name)")
                    }
                }
            }
        }
    }

    func testTheRightCountriesAreNamed() {
        func touched(_ id: String, _ continent: Continent) -> [String] {
            let shape = LandmarkMap.all[continent]![landmark(id)]!
            return CountryHints.candidates(around: shape, on: maps[continent]!).touched.map(\.code)
        }
        XCTAssertEqual(Set(touched("pyrenees", .europe)).subtracting(["ad"]), ["es", "fr"], "Andorra may slip through")
        XCTAssertEqual(touched("nile", .africa).prefix(2), ["sd", "eg"])
        XCTAssertTrue(Set(touched("baltic-sea", .europe)).isSuperset(of: ["se", "fi", "pl", "ee"]))
        XCTAssertFalse(touched("alps", .europe).contains("es"))
    }

    func testCountriesDontGiveTheAnswerAway() {
        func givesAway(_ code: String, _ id: String) -> Bool {
            CountryHints.givesAway(Country.allPlaces.first { $0.code == code }!, landmark(id))
        }
        for (code, id) in [("br", "brazilian-highlands"), ("ne", "niger"), ("ng", "niger"), ("no", "norwegian-sea"),
                           ("pg", "new-guinea-highlands"), ("td", "lake-chad"), ("na", "namib"), ("jp", "sea-of-japan"),
                           ("mx", "gulf-of-mexico"), ("py", "paraguay"), ("cn", "south-china-sea"), ("cd", "congo")] {
            XCTAssertTrue(givesAway(code, id), "\(code) for \(id)")
        }
        for (code, id) in [("kr", "south-china-sea"), ("gb", "north-sea"), ("in", "indus"), ("py", "parana"),
                           ("za", "south-china-sea"), ("us", "colorado")] {
            XCTAssertFalse(givesAway(code, id), "\(code) for \(id)")
        }
    }

    // MARK: - Moving

    /// The countries' own map ends in the middle of the Urals.
    func testLandmarksAreClearOfTheEdge() {
        for view in [CGSize(width: 362, height: 452), CGSize(width: 335, height: 270), CGSize(width: 780, height: 800)] {
            for (continent, map) in LandmarkMap.all {
                for shape in map.shapes where !shape.landmark.kind.isSea {
                    let camera = MapCamera(framing: shape.focus, within: map.bounds(on: maps[continent]!), in: view)
                    // All of it, not only the part on the map.
                    let frame = shape.bounds.applying(camera.transform(in: view))
                    // The Andes are as long as the map is high.
                    let room: CGFloat = shape.landmark.id == "andes" ? 8 : 24
                    let isClear = CGRect(origin: .zero, size: view).insetBy(dx: room, dy: room).contains(frame)
                    XCTAssertTrue(isClear, "\(shape.landmark.name) in \(continent.rawValue) at \(view)")
                }
            }
        }
    }

    /// The outlines stop somewhere beyond the edge, and there it would look like open sea.
    func testTheMapNeverShowsWhereTheOutlinesStop() {
        for (continent, map) in LandmarkMap.all {
            let bounds = map.bounds(on: maps[continent]!), size = maps[continent]!.size
            // As in scripts/build_map_shapes.py.
            let height = max(size.height + 0.56 * size.width, size.width / 0.6)
            let drawn = (size.height / 2 - height / 2 - 1)...(size.height / 2 + height / 2 + 1)
            for view in [CGSize(width: 362, height: 452), CGSize(width: 335, height: 270), CGSize(width: 780, height: 800)] {
                for zoom in [1, 1.5, 2, 3, 5, 8, 16] as [CGFloat] {
                    for y in [-99_999, 99_999] as [CGFloat] {
                        let visible = MapCamera(bounds, zoom: zoom, center: CGPoint(x: 0, y: y)).visibleRect(in: view)
                        XCTAssertTrue(drawn.contains(visible.minY) && drawn.contains(visible.maxY), "\(continent.rawValue) at \(zoom)")
                    }
                }
            }
        }
    }

    func testTheMapMovesInOnSmallLandmarks() {
        let view = CGSize(width: 353, height: 450), bounds = LandmarkMap.all[.europe]!.bounds(on: maps[.europe]!)
        let alps = LandmarkMap.all[.europe]![landmark("alps")]!.focus
        let close = MapCamera(framing: alps, within: bounds, in: view)
        XCTAssertGreaterThan(close.zoom, 1.5)
        let visible = close.visibleRect(in: view)
        XCTAssertTrue(visible.minX < alps.minX && visible.maxX > alps.maxX && visible.minY < alps.minY && visible.maxY > alps.maxY)
        let atlantic = LandmarkMap.all[.europe]![landmark("atlantic-ocean")]!.focus
        XCTAssertEqual(MapCamera(framing: atlantic, within: bounds, in: view), MapCamera(bounds))
        // A closer zoom stays, as long as the landmark fits.
        let thames = LandmarkMap.all[.europe]![landmark("thames")]!.focus
        let closest = MapCamera(bounds, zoom: 7, center: .zero)
        let framed = MapCamera(framing: thames, within: bounds, in: view)
        XCTAssertEqual(closest.moved(to: thames, from: framed, in: view).zoom, 7)
    }

    // MARK: - Choices

    func testOptionsAreFourOfTheSameKind() {
        for continent in Continent.allCases {
            for target in LandmarkQuestion.pool(on: continent, difficulty: .normal) {
                let options = LandmarkQuestion.makeOptions(for: target, on: continent)
                XCTAssertEqual(Set(options).count, 4, target.name)
                XCTAssertTrue(options.contains(target))
                XCTAssertTrue(options.allSatisfy { $0.kind == target.kind }, target.name)
                XCTAssertFalse(options.contains { $0.id == target.partOf || $0.partOf == target.id }, target.name)
            }
        }
    }

    // MARK: - Typing

    func testEveryNameCountsForItsOwnLandmarkOnly() {
        for target in Landmark.all {
            for name in [target.name] + target.aliases {
                for other in Landmark.all {
                    XCTAssertEqual(LandmarkQuestion.matchesTyped(name, landmark: other), other == target,
                                   "\(name) for \(other.name)")
                }
            }
        }
    }

    func testForgivingButNotTooForgiving() {
        let accepted = [("river nile", "nile"), ("the himalaya", "himalayas"), ("Mediteranean", "mediterranean-sea"),
                        ("rockies", "rocky-mountains"), ("ural", "urals"), ("victoria", "lake-victoria"),
                        ("Parana River", "parana"), ("saint lawrence", "st-lawrence"), ("Taupo", "lake-taupo"),
                        ("empty quarter", "rub-al-khali"), ("po", "po"), ("gulf of america", "gulf-of-mexico"),
                        ("great dividing", "great-dividing-range"), ("atlantic", "atlantic-ocean")]
        for (text, id) in accepted { XCTAssertTrue(LandmarkQuestion.matchesTyped(text, landmark: landmark(id)), text) }
        let rejected = [("river", "nile"), ("sea", "red-sea"), ("rhine", "rhone"), ("", "po"), ("lake", "lake-erie"),
                        ("great", "great-salt-lake"), ("indian", "indus")]
        for (text, id) in rejected { XCTAssertFalse(LandmarkQuestion.matchesTyped(text, landmark: landmark(id)), text) }
    }

    // MARK: - A round

    func testARoundEndsWhenEverythingIsNamed() {
        let model = LandmarkQuizModel()
        model.start(maps[.southAmerica]!)
        let missed = model.target!
        model.choose(model.options.first { $0 != missed }!)
        XCTAssertEqual(model.wasCorrect, false)
        model.choose(missed)
        XCTAssertEqual(model.marks, [missed.id: .missed], "only the first answer counts")
        model.next()
        while let target = model.target {
            model.choose(target)
            model.next()
        }
        XCTAssertTrue(model.isFinished)
        XCTAssertEqual(model.filledCount, model.pool.count)
        XCTAssertEqual(model.firstTryCount, model.pool.count - 1)
        XCTAssertEqual(model.neededMoreTries, [missed])
        model.leave()
        XCTAssertNil(model.map)
        XCTAssertFalse(model.isFinished)
    }

    func testHardIsTyped() {
        let model = LandmarkQuizModel()
        model.start(maps[.oceania]!)
        XCTAssertEqual(model.options.count, 4)
        model.setDifficulty(.hard)
        XCTAssertTrue(model.options.isEmpty)
        let first = model.target!
        model.submit(first.name.lowercased())
        XCTAssertEqual(model.marks[first.id], .firstTry)
        model.next()
        let second = model.target!
        model.giveUp()
        XCTAssertEqual(model.marks[second.id], .missed)
    }

    func testLightingUpALandmark() {
        let model = MapExploreModel()
        model.open(maps[.africa]!)
        model.select(landmark: landmark("nile"))
        XCTAssertEqual(model.selectedLandmark?.name, "Nile")
        XCTAssertEqual(model.selectionNumber, 1)
        XCTAssertNil(model.selected, "the countries keep their own")
        model.select(landmark: nil)
        XCTAssertNil(model.selectedLandmark)
        model.select(landmark: landmark("nile"))
        model.close()
        XCTAssertNil(model.selectedLandmark)
    }

    // MARK: - On the card

    func testEveryKindHasAnIcon() {
        for kind in Landmark.Kind.allCases { XCTAssertNotNil(UIImage(systemName: kind.icon), kind.icon) }
    }

    /// As in `MapExploreTests.testTheCardsWordsFitASmallIPhone`.
    func testTheCardsWordsFitASmallIPhone() {
        let regular = UITraitCollection(preferredContentSizeCategory: .large), width: CGFloat = 375 - 40 - 28 - 72 - 14
        let caption = UIFont.preferredFont(forTextStyle: .caption1, compatibleWith: regular)
        let title = UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .title3, compatibleWith: regular).pointSize)
        for landmark in Landmark.all {
            let name = (landmark.name as NSString).size(withAttributes: [.font: title]).width
            XCTAssertLessThanOrEqual(name * 0.6, width, landmark.name)
            let height = (landmark.fact as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: caption], context: nil
            ).height
            XCTAssertLessThan(height, caption.lineHeight * 2.5, landmark.fact)
        }
    }
}
