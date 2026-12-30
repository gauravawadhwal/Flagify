import XCTest
@testable import Flagify

@MainActor
final class CapitalTests: XCTestCase {
    private static let maps = ContinentMap.loadAll()

    private func country(_ code: String) -> Country { Country.all.first { $0.code == code }! }

    // MARK: - The list

    func testEveryCountryHasOneCapital() {
        XCTAssertEqual(Set(Capital.all.map(\.code)).count, Capital.all.count, "Found a duplicate code")
        for country in Country.all { XCTAssertNotNil(country.capital, country.name) }
        let without = Country.territories.filter { $0.capital == nil }.map(\.code)
        XCTAssertEqual(Set(without), ["eh", "gi", "hk", "mo", "tk"])
        XCTAssertTrue(Country.territories.allSatisfy { $0.capital?.isAsked != true })
    }

    func testCapitalsAreWellFormed() {
        for capital in Capital.all {
            XCTAssertFalse(capital.name.isEmpty, capital.code)
            XCTAssertTrue((-90...90).contains(capital.latitude), capital.name)
            XCTAssertTrue((-180...180).contains(capital.longitude), capital.name)
            if let note = capital.note { XCTAssertLessThanOrEqual(note.count, 60, "\(note) won't fit the card") }
        }
        let asked = Capital.all.filter(\.isAsked).map(\.name)
        XCTAssertEqual(Set(asked).count, asked.count, "Two countries share a capital's name")
    }

    func testABigCityIsReallyWrong() {
        for capital in Capital.all {
            guard let bigCity = capital.bigCity else { continue }
            XCTAssertFalse(([capital.name] + capital.aliases + capital.others).contains(bigCity), capital.name)
        }
    }

    func testOnlyUnfairQuestionsAreLeftOut() {
        let left = Country.all.filter { $0.capital?.isAsked == false }.map(\.code)
        XCTAssertEqual(Set(left), ["sg", "mc", "va", "nr", "il", "ps"])
        XCTAssertEqual(CapitalQuestion.pool(from: Country.all).count, 191)
        // Explore has to say why.
        for code in ["nr", "il", "ps"] { XCTAssertNotNil(country(code).capital?.note, code) }
    }

    // MARK: - On the map

    /// Fails when the maps were rebuilt without `scripts/build_capital_dots.py`.
    func testEveryCapitalIsInItsCountry() throws {
        for map in Self.maps.values {
            for (code, shape) in map.shapes {
                guard let capital = Capital.byCode[code] else { continue }
                let dot = try XCTUnwrap(capital.dot, "\(capital.name) has no dot")
                // On a simplified coast it may be just off the land.
                let ring = stride(from: 0.0, to: 360, by: 30).map { angle in
                    CGPoint(x: dot.point.x + 20 * cos(angle * .pi / 180), y: dot.point.y + 20 * sin(angle * .pi / 180))
                }
                // An atoll can be thinner than the gaps in the ring.
                let isNear = shape.distance(to: dot.point) <= 20
                XCTAssertTrue(isNear || ([dot.point] + ring).contains(where: shape.contains), capital.name)

                if let closeUp = dot.closeUp {
                    XCTAssertNotNil(shape.closeUp, capital.name)
                    XCTAssertTrue((0...ContinentMap.CloseUp.width).contains(closeUp.x), capital.name)
                    XCTAssertTrue((0...ContinentMap.CloseUp.width).contains(closeUp.y), capital.name)
                }
            }
        }
    }

    // MARK: - Choices

    func testOptionsAreFourDifferentCitiesWithTheCapital() {
        for map in Self.maps.values {
            for difficulty in [Difficulty.easy, .normal] {
                let pool = CapitalQuestion.pool(from: Country.mapPool(from: map.places, difficulty: difficulty))
                for target in pool {
                    let options = CapitalQuestion.makeOptions(for: target, pool: pool, map: map,
                                                              includesBigCity: difficulty != .easy)
                    XCTAssertEqual(Set(options).count, 4, target.name)
                    XCTAssertTrue(options.contains(target.capital!.name), target.name)
                    XCTAssertTrue(Set(options).isDisjoint(with: target.capital!.others), target.name)
                    if difficulty != .easy, let bigCity = target.capital!.bigCity {
                        XCTAssertTrue(options.contains(bigCity), target.name)
                    }
                }
            }
        }
    }

    // MARK: - Typing

    func testEveryNameCountsForItsOwnCountryOnly() {
        let asked = CapitalQuestion.pool(from: Country.all)
        for target in asked {
            let capital = target.capital!
            for name in [capital.name] + capital.aliases + capital.others {
                XCTAssertTrue(CapitalQuestion.matchesTyped(name, country: target), "\(name) for \(target.name)")
                for other in asked where other != target {
                    XCTAssertFalse(CapitalQuestion.matchesTyped(name, country: other), "\(name) for \(other.name)")
                }
            }
            if let bigCity = capital.bigCity {
                XCTAssertFalse(CapitalQuestion.matchesTyped(bigCity, country: target), bigCity)
            }
        }
    }

    func testForgivingButNotTooForgiving() {
        let accepted = [("bogota", "co"), ("Reykjavik", "is"), ("St Johns", "ag"), ("washington dc", "us"),
                        ("Canbera", "au"), ("Buenos", "ar"), ("Ndjamena", "td"), ("Kiev", "ua"),
                        ("La Paz", "bo"), ("Cape Town", "za"), ("Luxembourg", "lu")]
        for (text, code) in accepted {
            XCTAssertTrue(CapitalQuestion.matchesTyped(text, country: country(code)), text)
        }
        let rejected = [("Sydney", "au"), ("Mexico", "mx"), ("Kuwait", "kw"), ("Kingston", "vc"),
                        ("Rome", "tg"), ("Port", "ht"), ("", "fr")]
        for (text, code) in rejected {
            XCTAssertFalse(CapitalQuestion.matchesTyped(text, country: country(code)), text)
        }
    }

    // MARK: - Stars and names on the map

    func testStarsAndNamesNeverOverlapOrLeaveTheMap() {
        let style = MapLabelStyle()
        let reach = CapitalStar.radius - 0.1
        for view in [CGSize(width: 353, height: 440), CGSize(width: 335, height: 270)] {
            for map in Self.maps.values {
                let whole = MapCamera(map).scale(in: view)
                let labels = CapitalLabels.place(on: map, wholeScale: whole, measure: style.measure)
                for step in 0...20 {
                    let scale = whole * pow(map.maxZoom, CGFloat(step) / 20)
                    let transform = CGAffineTransform(scaleX: scale, y: scale)
                    let edge = CGRect(x: 0, y: 0, width: map.size.width * scale, height: map.size.height * scale)
                        .insetBy(dx: -1, dy: -1)
                    let stars = labels.stars.filter { $0.value <= scale }.map { code, _ in
                        let center = Capital.dots[code]!.point.applying(transform)
                        return (code: code, frame: CGRect(x: center.x - reach, y: center.y - reach,
                                                          width: 2 * reach, height: 2 * reach))
                    }
                    let names = labels.names.filter { $0.value.minScale <= scale }
                        .map { (code: $0.key, frame: $0.value.frame(transform).insetBy(dx: 0.1, dy: 0.1)) }
                    for name in names { XCTAssertTrue(edge.contains(name.frame), "\(name.code) is cut off") }
                    XCTAssertTrue(Set(names.map(\.code)).isSubset(of: stars.map(\.code)), "a name without its star")
                    let all = stars + names
                    for (index, one) in all.enumerated() {
                        for other in all[..<index] {
                            XCTAssertFalse(one.frame.intersects(other.frame), "\(one.code) is on \(other.code)")
                        }
                    }
                }
            }
        }
    }

    func testNearlyEveryCapitalShowsWhenZoomedIn() {
        let style = MapLabelStyle()
        for map in Self.maps.values {
            let whole = MapCamera(map).scale(in: CGSize(width: 353, height: 440))
            let labels = CapitalLabels.place(on: map, wholeScale: whole, measure: style.measure)
            func count(_ zoom: CGFloat) -> Int { labels.names.values.filter { $0.minScale <= whole * zoom * 1.001 }.count }
            XCTAssertGreaterThanOrEqual(count(1), 5, map.continent.rawValue)
            // Only Ramallah is too close to Jerusalem to ever come apart from it.
            let hidden = labels.names.filter { $0.value.minScale > whole * map.maxZoom }.keys.sorted()
            XCTAssertEqual(hidden, map.continent == .asia ? ["ps"] : [], map.continent.rawValue)
        }
    }

    func testTheNameOfTheLitUpCapitalKeepsClear() {
        let view = CGRect(x: 0, y: 0, width: 300, height: 300), size = CGSize(width: 60, height: 12)
        func center(_ star: CGPoint, clearOf taken: [CGRect] = []) -> CGPoint? {
            CapitalStar.nameCenter(besides: star, size: size, clearOf: taken) { view.contains($0) }
        }
        XCTAssertGreaterThan(center(CGPoint(x: 150, y: 150))!.x, 150)
        XCTAssertLessThan(center(CGPoint(x: 290, y: 150))!.x, 290, "it would leave the map on the right")
        let right = CGRect(x: 160, y: 140, width: 80, height: 20)
        XCTAssertLessThan(center(CGPoint(x: 150, y: 150), clearOf: [right])!.x, 150)
        XCTAssertNil(center(CGPoint(x: 150, y: 150), clearOf: [view]))
    }

    // MARK: - A round

    private func game(_ continent: Continent, _ difficulty: Difficulty = .normal) -> MapQuizModel {
        let model = MapQuizModel(difficulty: difficulty)
        model.start(Self.maps[continent]!, about: .capitals)
        return model
    }

    func testRoundAsksForCapitalsOfCountriesOnly() {
        let model = game(.southAmerica)
        XCTAssertEqual(model.pool.count, 12, "French Guiana and the Falklands are left out")
        XCTAssertFalse(model.hasTerritories)
        XCTAssertTrue(model.options.isEmpty)
        while let target = model.target {
            XCTAssertEqual(model.cityOptions.count, 4)
            model.choose(city: target.capital!.name)
            XCTAssertEqual(model.wasCorrect, true)
            model.next()
        }
        XCTAssertTrue(model.isFinished)
        XCTAssertEqual(model.firstTryCount, 12)
        model.playAgain()
        XCTAssertEqual(model.subject, .capitals)
        XCTAssertEqual(model.pool.count, 12)
    }

    func testMissedCapitalComesBack() {
        let model = game(.southAmerica)
        while model.target?.code != "br" {
            model.choose(city: model.target!.capital!.name)
            model.next()
        }
        model.choose(city: "São Paulo")
        XCTAssertEqual(model.wasCorrect, false)
        XCTAssertTrue(model.pickedBigCity)
        XCTAssertEqual(model.marks["br"], .missed)
        model.next()
        XCTAssertFalse(model.pickedBigCity)
        XCTAssertNil(model.selectedCity)
    }

    func testTypedCapitals() {
        let model = game(.europe, .hard)
        XCTAssertTrue(model.cityOptions.isEmpty)
        let first = model.target!
        model.submit(first.capital!.name.lowercased())
        XCTAssertEqual(model.marks[first.code], .firstTry)
        model.next()
        let second = model.target!
        model.submit(second.name + " Atlantis")
        XCTAssertEqual(model.marks[second.code], .missed)
    }

    // MARK: - Looking around

    func testRevealingACapitalLastsUntilTheNextTap() {
        let map = Self.maps[.southAmerica]!
        let model = MapExploreModel()
        model.open(map)
        model.revealCapital()
        XCTAssertFalse(model.isCapitalRevealed, "nothing is lit up")
        model.select(map.places[0])
        model.revealCapital()
        XCTAssertTrue(model.isCapitalRevealed)
        model.select(map.places[1])
        XCTAssertFalse(model.isCapitalRevealed)
    }
}
