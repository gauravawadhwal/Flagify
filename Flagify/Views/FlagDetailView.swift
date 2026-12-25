import SwiftUI
import UIKit

/// A flag opened full size, and whether its country may be named yet.
struct FlagDetail: Identifiable, Equatable {
    let country: Country
    /// False while the flag is still the question, so nothing on screen or in
    /// VoiceOver gives the answer away.
    let revealsName: Bool

    var id: String { country.id }
    var title: String { revealsName ? country.fullName : "Which country is this?" }
    var accessibilityLabel: String { revealsName ? "Flag of \(country.fullName)" : "Flag to guess" }
}

/// A full-screen look at one flag: pinch or double-tap to zoom, drag to move around.
struct FlagDetailView: View {
    let detail: FlagDetail
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Mid-grey, so the edges of white and black flags both show.
                ZoomableFlag(detail: detail)
                    .background(Color(.systemGray3))
                Text("Pinch or double-tap to zoom")
                    .font(.footnote)
                    .foregroundStyle(Color.quietText)
                    .padding(.vertical, 10)
            }
            .navigationTitle(detail.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct ZoomableFlag: UIViewRepresentable {
    let detail: FlagDetail

    func makeUIView(context: Context) -> ZoomableFlagScrollView {
        ZoomableFlagScrollView()
    }

    func updateUIView(_ view: ZoomableFlagScrollView, context: Context) {
        view.show(detail.country.flagImage.flatMap { UIImage(named: $0) }, label: detail.accessibilityLabel)
    }
}

/// Fits an image to its bounds, centered, and lets it be zoomed from there.
final class ZoomableFlagScrollView: UIScrollView, UIScrollViewDelegate {
    /// The flag images are 1280 pixels wide, which still looks clean at this zoom.
    static let maximumZoom: CGFloat = 5
    static let doubleTapZoom: CGFloat = 2.5
    private static let margin: CGFloat = 12

    let imageView = UIImageView()
    private var fittedSize: CGSize = .zero

    init() {
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = Self.maximumZoom
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        accessibilityIdentifier = "zoomableFlag"

        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        imageView.accessibilityIgnoresInvertColors = true
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ image: UIImage?, label: String) {
        imageView.accessibilityLabel = label
        guard imageView.image !== image else { return }
        imageView.image = image
        fittedSize = .zero
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Also runs on every scroll, so refit only when the size really changed.
        if bounds.size != fittedSize { fitImage() }
    }

    private func fitImage() {
        let space = bounds.insetBy(dx: Self.margin, dy: Self.margin).size
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0,
              space.width > 0, space.height > 0 else { return }
        fittedSize = bounds.size
        zoomScale = 1
        let scale = min(space.width / image.size.width, space.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        imageView.frame = CGRect(origin: .zero, size: size)
        contentSize = size
        centerImage()
        contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
    }

    /// Keeps the flag in the middle while it's smaller than the screen.
    private func centerImage() {
        let x = max(0, (bounds.width - contentSize.width) / 2)
        let y = max(0, (bounds.height - contentSize.height) / 2)
        contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }

    @objc private func doubleTapped(_ recognizer: UITapGestureRecognizer) {
        toggleZoom(at: recognizer.location(in: imageView))
    }

    /// Zooms in on a point of the unzoomed flag, or back out if already zoomed.
    func toggleZoom(at point: CGPoint, animated: Bool = true) {
        guard zoomScale <= minimumZoomScale else {
            setZoomScale(minimumZoomScale, animated: animated)
            return
        }
        let size = CGSize(width: bounds.width / Self.doubleTapZoom,
                          height: bounds.height / Self.doubleTapZoom)
        zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                        width: size.width, height: size.height),
             animated: animated)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerImage() }
}

#Preview {
    FlagDetailView(detail: FlagDetail(country: Country.all.first { $0.name == "Mexico" }!,
                                      revealsName: true))
}
