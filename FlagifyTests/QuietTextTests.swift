import SwiftUI
import XCTest
@testable import Flagify

/// Small print has to stay readable: at least 4.5 to 1 against what is behind it.
final class QuietTextTests: XCTestCase {
    func testContrastOnEveryBackground() {
        for scheme in [ColorScheme.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            func rgba(_ color: Color) -> [Double] {
                let c = color.resolve(in: environment)
                return [c.red, c.green, c.blue, c.opacity].map(Double.init)
            }

            let page = rgba(Color(.systemBackground))
            var backgrounds = [page, rgba(Color(.secondarySystemBackground)),
                               rgba(Color(.secondarySystemGroupedBackground))]
            // The top of each screen, where its colour is strongest.
            backgrounds += AppScreen.allCases.map { blend(rgba($0.wash.opacity(0.22)), over: page) }

            for background in backgrounds {
                let text = blend(rgba(.quietText), over: background)
                XCTAssertGreaterThanOrEqual(contrast(text, background), 4.5, "\(scheme) on \(background)")
            }
        }
    }

    private func blend(_ top: [Double], over bottom: [Double]) -> [Double] {
        (0..<3).map { top[$0] * top[3] + bottom[$0] * (1 - top[3]) }
    }

    /// The WCAG contrast ratio.
    private func contrast(_ a: [Double], _ b: [Double]) -> Double {
        func luminance(_ color: [Double]) -> Double {
            let linear = color.prefix(3).map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
