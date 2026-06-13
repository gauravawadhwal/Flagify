import XCTest
@testable import Flagify

/// Tests for the difficulty pools and Hard-mode selection weights.
final class DifficultyTests: XCTestCase {

    // MARK: - Enum basics

    func testAllCasesInOrder() {
        XCTAssertEqual(Difficulty.allCases, [.easy, .normal, .hard])
    }

    func testEveryCaseHasACaption() {
        for d in Difficulty.allCases {
            XCTAssertFalse(d.caption.isEmpty, "\(d) should have a caption")
        }
    }

    // MARK: - Pools

    func testEasyPoolIsExactlyTheEasyCodes() {
        let pool = Country.pool(for: .easy)
        XCTAssertEqual(pool.count, Country.easyCodes.count)
        for c in pool {
            XCTAssertTrue(Country.easyCodes.contains(c.code),
                          "\(c.code) is in the easy pool but not in easyCodes")
        }
    }

    func testNormalAndHardPoolsAreTheFullSet() {
        XCTAssertEqual(Country.pool(for: .normal).count, Country.all.count)
        XCTAssertEqual(Country.pool(for: .hard).count, Country.all.count)
    }

    // MARK: - Weights

    func testNonHardModesAreUniform() {
        // In Easy/Normal every country weighs the same, regardless of fame.
        let obscure = country("tv")  // Tuvalu
        XCTAssertEqual(Country.weight(for: obscure, difficulty: .easy), 1)
        XCTAssertEqual(Country.weight(for: obscure, difficulty: .normal), 1)
    }

    func testHardModeWeightsByObscurity() {
        XCTAssertEqual(Country.weight(for: country("us"), difficulty: .hard), 1, "well-known")
        XCTAssertEqual(Country.weight(for: country("uy"), difficulty: .hard), 3, "mid (neither set)")
        XCTAssertEqual(Country.weight(for: country("tv"), difficulty: .hard), 9, "obscure")
    }

    // MARK: - Helper

    private func country(_ code: String) -> Country {
        guard let c = Country.all.first(where: { $0.code == code }) else {
            fatalError("Test setup error: no country with code '\(code)'")
        }
        return c
    }
}
