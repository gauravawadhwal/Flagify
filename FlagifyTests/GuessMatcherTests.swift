import XCTest
@testable import Flagify

/// Tests for the phonetic guess matcher used by the voice quiz.
/// `@testable import` lets us reach `GuessMatcher`, which is internal (not public).
final class GuessMatcherTests: XCTestCase {

    /// Look up a real country from the app's data by ISO code, so tests run
    /// against the same `Country` values the app uses (aliases are keyed by code).
    private func country(_ code: String) -> Country {
        guard let c = Country.allPlaces.first(where: { $0.code == code }) else {
            fatalError("Test setup error: no country with code '\(code)'")
        }
        return c
    }

    private func assertMatch(_ said: String, _ code: String,
                             file: StaticString = #file, line: UInt = #line) {
        XCTAssertTrue(GuessMatcher.matches(said, country: country(code)),
                      "'\(said)' should match \(code)", file: file, line: line)
    }

    private func assertNoMatch(_ said: String, _ code: String,
                               file: StaticString = #file, line: UInt = #line) {
        XCTAssertFalse(GuessMatcher.matches(said, country: country(code)),
                       "'\(said)' should NOT match \(code)", file: file, line: line)
    }

    // MARK: - Exact and case/diacritic insensitivity

    func testExactName() {
        assertMatch("France", "fr")
    }

    func testLowercase() {
        assertMatch("france", "fr")
    }

    func testDiacriticsIgnored() {
        // "Türkiye" should fold to "turkiye", an alias of Turkey.
        assertMatch("Türkiye", "tr")
    }

    // MARK: - Phonetic / fuzzy spelling

    func testPhoneticNearMiss() {
        // The classic: a misheard "Chile".
        assertMatch("Chilly", "cl")
    }

    func testFuzzySpelling() {
        // One transposed/dropped letter still passes the edit-distance layer.
        assertMatch("Belgum", "be")
    }

    // MARK: - Aliases

    func testUSAliases() {
        assertMatch("USA", "us")
        assertMatch("America", "us")
        assertMatch("the states", "us")
    }

    func testUKAliases() {
        assertMatch("UK", "gb")
        assertMatch("Britain", "gb")
        assertMatch("England", "gb")
    }

    func testHistoricalAndAlternateNames() {
        assertMatch("Burma", "mm")        // Myanmar
        assertMatch("Swaziland", "sz")    // Eswatini
        assertMatch("Ivory Coast", "ci")  // Côte d'Ivoire
        assertMatch("Korea", "kr")        // South Korea
        assertMatch("Czech", "cz")        // Czechia
    }

    // MARK: - Embedded phrases (people often narrate)

    func testCountryEmbeddedInSentence() {
        assertMatch("i think it's france", "fr")
    }

    // MARK: - Short codes require a whole-word hit

    func testShortAliasWholeWord() {
        assertMatch("uk", "gb")
    }

    // MARK: - Negatives (guard against over-matching)

    func testWrongCountryRejected() {
        assertNoMatch("France", "de")   // France is not Germany
        assertNoMatch("Spain", "fr")
        assertNoMatch("Chile", "ar")    // Chile is not Argentina
    }

    func testTooShortIsRejected() {
        assertNoMatch("a", "fr")
        assertNoMatch("", "fr")
    }

    // MARK: - Typed answers

    private func assertTyped(_ text: String, _ code: String, _ expected: Bool,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(GuessMatcher.matchesTyped(text, country: country(code)), expected,
                       "typing '\(text)' for \(code)", file: file, line: line)
    }

    func testTypingAnyFullNameMatchesOnlyThatPlace() {
        for typed in Country.allPlaces {
            for target in Country.allPlaces {
                XCTAssertEqual(GuessMatcher.matchesTyped(typed.name, country: target), typed == target,
                               "typing '\(typed.name)' for \(target.name)")
            }
        }
    }

    func testTypedTyposAndShortForms() {
        assertTyped("  portugul ", "pt", true)
        assertTyped("Phillipines", "ph", true)
        assertTyped("cote d'ivoire", "ci", true)
        assertTyped("Bosnia", "ba", true)
        assertTyped("Sao Tome", "st", true)
        assertTyped("St Lucia", "lc", true)
        assertTyped("St. Kitts & Nevis", "kn", true)
        assertTyped("the gambia", "gm", true)
        assertTyped("USA", "us", true)
    }

    func testTypedTerritories() {
        assertTyped("french guiana", "gf", true)
        assertTyped("French Guiana (France)", "gf", true)
        assertTyped("Guyana", "gf", false)
        assertTyped("Guiana", "gy", true)
        assertTyped("Samoa", "as", false)
        assertTyped("Falklands", "fk", true)
        assertTyped("Macau", "mo", true)
        assertTyped("Curacao", "cw", true)
        assertTyped("St Barts", "bl", true)
        assertTyped("Virgin Islands", "vg", true)
        assertTyped("Virgin Islands", "vi", true)
        assertTyped("Saint Martin", "sx", false)
        assertTyped("France", "gf", false)
        assertTyped("French", "pf", false)
    }

    func testTypedLookAlikesAreRejected() {
        // The spoken matcher lets these through because they sound alike.
        assertTyped("Niger", "ng", false)
        assertTyped("Austria", "au", false)
        assertTyped("Mali", "mw", false)
        // Too vague to say which country is meant.
        assertTyped("Guinea", "gw", false)
        assertTyped("Saint", "lc", false)
        assertTyped("South", "za", false)
        assertTyped("", "fr", false)
    }
}
