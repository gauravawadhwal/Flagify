import XCTest
@testable import Flagify

/// Sanity checks on the bundled country list. These catch data-entry mistakes
/// (a duplicate code, a typo'd code in a difficulty set, a bad coordinate)
/// that would otherwise show up as a weird bug in the running app.
final class CountryDataTests: XCTestCase {

    func testHasAllSovereignCountries() {
        XCTAssertEqual(Country.all.count, 197)
    }

    func testCodesAreUnique() {
        let codes = Country.all.map(\.code)
        XCTAssertEqual(Set(codes).count, codes.count, "Found a duplicate country code")
    }

    func testEveryCountryIsWellFormed() {
        for c in Country.all {
            XCTAssertFalse(c.name.isEmpty, "empty name for \(c.code)")
            XCTAssertFalse(c.flag.isEmpty, "missing flag emoji for \(c.code)")
            XCTAssertEqual(c.code.count, 2, "code should be 2 letters: '\(c.code)'")
            XCTAssertEqual(c.code, c.code.lowercased(), "code should be lowercase: '\(c.code)'")
            XCTAssertTrue((-90...90).contains(c.latitude), "bad latitude for \(c.code)")
            XCTAssertTrue((-180...180).contains(c.longitude), "bad longitude for \(c.code)")
        }
    }

    func testDifficultySetsReferenceRealCountries() {
        let known = Set(Country.all.map(\.code))
        for code in Country.easyCodes {
            XCTAssertTrue(known.contains(code), "easyCodes has unknown code '\(code)'")
        }
        for code in Country.obscureCodes {
            XCTAssertTrue(known.contains(code), "obscureCodes has unknown code '\(code)'")
        }
    }

    func testEasyAndObscureSetsDoNotOverlap() {
        let overlap = Country.easyCodes.intersection(Country.obscureCodes)
        XCTAssertTrue(overlap.isEmpty, "A country can't be both easy and obscure: \(overlap)")
    }
}
