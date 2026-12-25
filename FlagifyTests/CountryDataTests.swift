import UIKit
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
        let codes = Country.allPlaces.map(\.code)
        XCTAssertEqual(Set(codes).count, codes.count, "Found a duplicate code")
        // They are used as identifiers too.
        XCTAssertEqual(Set(Country.allPlaces.map(\.name)).count, codes.count, "Found a duplicate name")
    }

    func testEveryCountryIsWellFormed() {
        XCTAssertFalse(Country.all.contains(where: \.isTerritory))
        for c in Country.all {
            XCTAssertFalse(c.name.isEmpty, "empty name for \(c.code)")
            XCTAssertFalse(c.flag.isEmpty, "missing flag emoji for \(c.code)")
            XCTAssertEqual(c.code.count, 2, "code should be 2 letters: '\(c.code)'")
            XCTAssertEqual(c.code, c.code.lowercased(), "code should be lowercase: '\(c.code)'")
            XCTAssertTrue((-90...90).contains(c.latitude), "bad latitude for \(c.code)")
            XCTAssertTrue((-180...180).contains(c.longitude), "bad longitude for \(c.code)")
        }
    }

    func testEveryTerritoryIsWellFormed() {
        XCTAssertEqual(Country.territories.count, 49)
        let codes = Set(Country.all.map(\.code))
        for c in Country.territories {
            XCTAssertTrue(c.isTerritory, c.name)
            XCTAssertFalse(c.territory!.status.isEmpty, c.name)
            XCTAssertEqual(c.code, c.code.lowercased())
            XCTAssertTrue((-90...90).contains(c.latitude), "bad latitude for \(c.code)")
            XCTAssertTrue((-180...180).contains(c.longitude), "bad longitude for \(c.code)")
            if case .sameAs(let owner) = c.territory!.flag { XCTAssertTrue(codes.contains(owner), c.name) }
        }
        XCTAssertEqual(Country.territories.filter { $0.territory!.owner == nil }.map(\.code), ["eh"])
    }

    func testEveryPlaceHasItsFlagImage() {
        for c in Country.allPlaces where c.code != "eh" {
            XCTAssertNotNil(c.flagImage.flatMap { UIImage(named: $0) }, "no flag for \(c.name)")
        }
    }

    func testTerritoriesShowTheirOwner() {
        func place(_ code: String) -> Country { Country.allPlaces.first { $0.code == code }! }
        XCTAssertEqual(place("fr").fullName, "France")
        XCTAssertEqual(place("gf").fullName, "French Guiana (France)")
        XCTAssertEqual(place("gf").flagImage, "fr")
        XCTAssertEqual(place("gl").flagAndName, "🇬🇱 Greenland (Denmark)")
        XCTAssertEqual(place("bq-sa").flagAndName, "Saba (Netherlands)")
        XCTAssertEqual(place("eh").fullName, "Western Sahara (disputed)")
        XCTAssertNil(place("eh").flagImage)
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
