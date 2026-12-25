import SwiftUI

extension Color {
    /// Small print. The system's secondary colour is too faint for it in light mode,
    /// most of all on a tinted background or a card.
    static let quietText = Color.primary.opacity(0.65)
}

/// The flag being asked, on its card. It takes whatever height is left on the screen,
/// within limits.
struct FlagCard: View {
    let code: String
    var border = Color.white.opacity(0.4)
    var borderWidth: CGFloat = 1

    static let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    var body: some View {
        // Decorative, or VoiceOver could read the image's name: the country code.
        Image(decorative: code)
            .resizable()
            .scaledToFit()
            .padding(18)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 100, idealHeight: 100, maxHeight: 240)
            .background(.thinMaterial, in: Self.shape)
            .overlay(Self.shape.strokeBorder(border, lineWidth: borderWidth))
            .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
    }
}

/// The main button of a screen, full width.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
    }
}

/// Lays out content for the height there is, and scrolls it only if it doesn't fit, as
/// with very large text on a small iPhone.
struct FitOrScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()  // Or the flag card's shadow is cut off at the sides.
        }
    }
}
