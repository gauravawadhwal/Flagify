import XCTest
@testable import Flagify

final class CapitalTests: XCTestCase {
    private static let maps = ContinentMap.loadAll()

    private func country(_ code: String) -> Country { Country.all.first { $0.code == code }! }

    // MARK: - The list

    func testEveryCountryHasOneCapital() {
        XCTAssertEqual(Set(Capital.all.map(\.code)).count, Capital.all.count, "Found a duplicate code")
        for country in Country.all { XCTAssertNotNil(country.capital, country.name) }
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
                let isNear = hypot(dot.point.x - shape.dot.x, dot.point.y - shape.dot.y) <= 60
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
            let countries = Country.all.filter { map.shapes[$0.code] != nil }
            for difficulty in [Difficulty.easy, .normal] {
                let pool = CapitalQuestion.pool(from: Country.mapPool(from: countries, difficulty: difficulty))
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
}
