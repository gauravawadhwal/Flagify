import XCTest
@testable import Flagify

/// Tests for a round of Map mode: filling, misses coming back, and the options.
@MainActor
final class MapQuizModelTests: XCTestCase {

    private static let maps = ContinentMap.loadAll()

    private func game(_ continent: Continent, _ difficulty: Difficulty = .normal) -> MapQuizModel {
        let model = MapQuizModel(difficulty: difficulty)
        model.start(Self.maps[continent]!)
        return model
    }

    private func answer(_ model: MapQuizModel, correctly: Bool) {
        let target = model.target!
        model.choose(correctly ? target : model.options.first { $0 != target }!)
    }

    // MARK: - Rounds

    func testPerfectRoundAsksEachCountryOnce() {
        let model = game(.southAmerica)
        var asked: [String] = []
        while let target = model.target {
            asked.append(target.code)
            answer(model, correctly: true)
            model.next()
        }
        XCTAssertEqual(asked.count, 12)
        XCTAssertEqual(Set(asked).count, 12)
        XCTAssertTrue(model.isFinished)
        XCTAssertEqual(model.firstTryCount, 12)
        XCTAssertTrue(model.neededMoreTries.isEmpty)
    }

    func testMissedCountryComesBackUntilNamed() {
        let model = game(.southAmerica)
        let missed = model.target!
        answer(model, correctly: false)
        XCTAssertEqual(model.wasCorrect, false)
        XCTAssertEqual(model.marks[missed.code], .missed)
        XCTAssertEqual(model.filledCount, 0)
        model.next()

        var turns = 0
        while model.target != missed {
            turns += 1
            answer(model, correctly: true)
            model.next()
        }
        XCTAssertEqual(turns, 11, "it should come back after the others")

        // Miss it again: it is the only one left, so it comes straight back.
        answer(model, correctly: false)
        model.next()
        XCTAssertEqual(model.target, missed)
        answer(model, correctly: true)
        XCTAssertEqual(model.marks[missed.code], .later)
        model.next()

        XCTAssertTrue(model.isFinished)
        XCTAssertEqual(model.filledCount, 12)
        XCTAssertEqual(model.firstTryCount, 11)
        XCTAssertEqual(model.neededMoreTries, [missed])
    }

    func testOnlyTheFirstAnswerCounts() {
        let model = game(.africa)
        let target = model.target!
        answer(model, correctly: false)
        model.choose(target)
        model.giveUp()
        XCTAssertEqual(model.wasCorrect, false)
        XCTAssertEqual(model.marks, [target.code: .missed])
    }

    func testLeavingAndReplaying() {
        let model = game(.oceania)
        answer(model, correctly: true)
        model.playAgain()
        XCTAssertTrue(model.marks.isEmpty)
        XCTAssertNotNil(model.target)
        model.leave()
        XCTAssertNil(model.map)
        XCTAssertNil(model.target)
        XCTAssertFalse(model.isFinished)
    }

    func testChangingDifficultyRestartsTheSameContinent() {
        let model = game(.europe)
        answer(model, correctly: true)
        model.setDifficulty(.hard)
        XCTAssertEqual(model.map?.continent, .europe)
        XCTAssertTrue(model.marks.isEmpty)
        XCTAssertTrue(model.options.isEmpty, "Hard has no choices")
    }

    // MARK: - Hard

    func testTypedAnswers() {
        let model = game(.asia, .hard)
        let first = model.target!
        model.submit(first.name.lowercased())
        XCTAssertEqual(model.marks[first.code], .firstTry)
        model.next()
        let second = model.target!
        model.submit("Atlantis")
        XCTAssertEqual(model.marks[second.code], .missed)
        model.next()
        let third = model.target!
        model.giveUp()
        XCTAssertEqual(model.marks[third.code], .missed)
    }

    // MARK: - Pools and options

    func testEasyPoolsAreBigEnoughAndOnTheirContinent() {
        for map in Self.maps.values {
            let easy = Country.mapPool(from: map.countries, difficulty: .easy)
            XCTAssertGreaterThanOrEqual(easy.count, 6, map.continent.rawValue)
            XCTAssertLessThan(easy.count, map.countries.count)
            XCTAssertEqual(Country.mapPool(from: map.countries, difficulty: .hard), map.countries)
        }
        XCTAssertTrue(Country.mapEasyExtras.isSubset(of: Set(Country.all.map(\.code))))
    }

    func testOptionsAreFourDifferentCountriesFromThePool() {
        for continent in Continent.allCases {
            for difficulty in [Difficulty.easy, .normal] {
                let model = game(continent, difficulty)
                while let target = model.target {
                    XCTAssertEqual(Set(model.options).count, 4)
                    XCTAssertTrue(model.options.contains(target))
                    XCTAssertTrue(model.options.allSatisfy(model.pool.contains))
                    answer(model, correctly: true)
                    model.next()
                }
            }
        }
    }
}
