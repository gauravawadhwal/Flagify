import XCTest
@testable import Flagify

/// App Store Connect refuses builds that use saved settings without declaring why.
final class PrivacyManifestTests: XCTestCase {
    func testDeclaresSavedSettings() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try NSDictionary(contentsOf: url, error: ())
        let declared = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let settings = declared.first {
            $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults"
        }
        XCTAssertEqual(settings?["NSPrivacyAccessedAPITypeReasons"] as? [String], ["CA92.1"])
    }
}
