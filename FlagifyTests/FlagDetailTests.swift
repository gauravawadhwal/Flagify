import XCTest
@testable import Flagify

@MainActor
final class FlagDetailTests: XCTestCase {

    func testUnansweredFlagNeverNamesItsCountry() {
        for country in Country.all {
            let detail = FlagDetail(country: country, revealsName: false)
            for text in [detail.title, detail.accessibilityLabel] {
                XCTAssertFalse(text.localizedCaseInsensitiveContains(country.name), "'\(text)' gives away \(country.name)")
                XCTAssertFalse(text.contains(country.flag), "'\(text)' gives away \(country.name)")
            }
        }
    }

    func testAnsweredFlagIsNamed() {
        let japan = Country.all.first { $0.code == "jp" }!
        let detail = FlagDetail(country: japan, revealsName: true)
        XCTAssertEqual(detail.title, "Japan")
        XCTAssertEqual(detail.accessibilityLabel, "Flag of Japan")
    }

    /// Zooming in shows detail only if the bundled image has it.
    func testEveryFlagImageIsLargeEnoughToZoom() {
        for country in Country.all {
            let image = UIImage(named: country.code)
            XCTAssertNotNil(image, "no flag image for \(country.name)")
            XCTAssertGreaterThanOrEqual(image?.cgImage?.width ?? 0, 1280, "small flag image for \(country.name)")
        }
    }

    func testFlagStartsWholeAndCentered() {
        let view = makeView(code: "jp")
        XCTAssertEqual(view.zoomScale, 1)
        XCTAssertLessThanOrEqual(view.imageView.frame.width, 390)
        XCTAssertGreaterThan(view.imageView.frame.width, 350)
        let shown = view.convert(view.imageView.frame, to: view.superview)
        XCTAssertEqual(shown.midX, 195, accuracy: 1)
        XCTAssertEqual(shown.midY, 350, accuracy: 1)
    }

    func testDoubleTapZoomsInOnThatSpotThenBackOut() {
        let view = makeView(code: "au")
        view.toggleZoom(at: CGPoint(x: 40, y: 40), animated: false)
        XCTAssertEqual(view.zoomScale, ZoomableFlagScrollView.doubleTapZoom, accuracy: 0.01)
        XCTAssertLessThan(view.contentOffset.x, 20, "should be looking at the left of the flag")

        view.toggleZoom(at: .zero, animated: false)
        XCTAssertEqual(view.zoomScale, 1, accuracy: 0.01)
    }

    func testRotatingFitsTheFlagAgain() {
        let view = makeView(code: "jp")
        view.toggleZoom(at: CGPoint(x: 100, y: 100), animated: false)
        view.frame = CGRect(x: 0, y: 0, width: 700, height: 390)
        view.layoutIfNeeded()
        XCTAssertEqual(view.zoomScale, 1)
        XCTAssertLessThanOrEqual(view.imageView.frame.height, 390)
        XCTAssertGreaterThan(view.imageView.frame.height, 350)
    }

    private func makeView(code: String) -> ZoomableFlagScrollView {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 700))
        let view = ZoomableFlagScrollView()
        view.frame = container.bounds
        container.addSubview(view)
        view.show(UIImage(named: code), label: "Flag")
        view.layoutIfNeeded()
        containers.append(container)
        return view
    }

    /// `superview` is weak, so something has to hold on to the containers.
    private var containers: [UIView] = []
}
