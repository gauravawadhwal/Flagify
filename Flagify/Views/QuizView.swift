import SwiftUI

/// The tap quiz: a flag, four multiple-choice answers, and a running score.
/// Rendered inside `ContentView`, which supplies the background and the tabs.
struct QuizView: View {
    let game: QuizGame
    @Binding var difficulty: Difficulty
    /// When set, presents a map sheet for the tapped country.
    @State private var mapCountry: Country?
    /// When set, shows that flag full screen.
    @State private var openFlag: FlagDetail?

    var body: some View {
        FitOrScroll {
            VStack(spacing: 16) {
                GameHeader(
                    title: "Question \(game.questionNumber)", subtitle: "Which country is this?",
                    score: game.score, difficulty: $difficulty, caption: \.caption
                )
                VStack(spacing: 16) {
                    flagCard
                    optionsList
                }
                .frame(maxHeight: .infinity, alignment: .top)
                footer
            }
        }
        .sheet(item: $mapCountry) { country in
            CountryMapView(country: country)
        }
        .fullScreenCover(item: $openFlag) { detail in
            FlagDetailView(detail: detail)
        }
    }

    // MARK: - Flag

    /// Tap or pinch the flag to open it full screen, before or after answering.
    private var flagCard: some View {
        let detail = FlagDetail(country: game.answer, revealsName: game.hasAnswered)
        return Button {
            openFlag = detail
        } label: {
            FlagCard(code: game.answer.code)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(7)
                        .background(.regularMaterial, in: Circle())
                        .padding(9)
                }
                .contentShape(FlagCard.shape)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            MagnifyGesture().onChanged { pinch in
                if pinch.magnification > 1, openFlag == nil { openFlag = detail }
            }
        )
        .accessibilityLabel(detail.accessibilityLabel)
        .accessibilityHint("Opens the flag full screen")
        .id(game.answer)
        .transition(.scale.combined(with: .opacity))
    }

    // MARK: - Options

    private var optionsList: some View {
        VStack(spacing: 10) {
            ForEach(game.options) { country in
                OptionButton(
                    country: country,
                    state: state(for: country),
                    hasAnswered: game.hasAnswered,
                    openFlag: { openFlag = FlagDetail(country: country, revealsName: true) },
                    action: {
                        if game.hasAnswered {
                            mapCountry = country
                        } else {
                            withAnimation(.snappy) { game.select(country) }
                        }
                    }
                )
            }
        }
    }

    private func state(for country: Country) -> OptionButton.State {
        guard game.hasAnswered else { return .idle }
        if country == game.answer { return .correct }
        if country == game.selected { return .wrong }
        return .dimmed
    }

    // MARK: - Footer

    /// Keeps its place before there is an answer, so nothing above it moves when there is.
    private var footer: some View {
        VStack(spacing: 8) {
            Text(result)
                .font(.headline)
                .foregroundStyle(game.pickedCorrectly ? .green : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("Tap a flag to open it, or a name to see the map")
                .font(.footnote)
                .foregroundStyle(Color.quietText)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "Next Flag") {
                withAnimation(.snappy) { game.next() }
            }
        }
        .padding(.bottom, 12)
        .opacity(game.hasAnswered ? 1 : 0)
        .allowsHitTesting(game.hasAnswered)
        .accessibilityHidden(!game.hasAnswered)
        .animation(.snappy, value: game.hasAnswered)
    }

    /// Blank until answered: this line is already laid out, and must not give the flag away.
    private var result: String {
        guard game.hasAnswered else { return " " }
        return game.pickedCorrectly ? "Correct! 🎉" : "It was \(game.answer.flag) \(game.answer.name)"
    }
}

/// A single multiple-choice answer that recolors based on the quiz state. Once answered,
/// it splits in two: the flag opens full screen, and the rest of the row opens the map.
private struct OptionButton: View {
    enum State { case idle, correct, wrong, dimmed }

    let country: Country
    let state: State
    let hasAnswered: Bool
    let openFlag: () -> Void
    let action: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if hasAnswered {
                flagButton
                    .transition(.scale.combined(with: .opacity))
            }
            Button(action: action) {
                HStack(spacing: 10) {
                    Text(country.name)
                        .font(.body.weight(.medium))
                        .multilineTextAlignment(.leading)
                    Spacer()
                    if hasAnswered {
                        Image(systemName: state == .correct ? "checkmark.circle.fill"
                            : state == .wrong ? "xmark.circle.fill" : "map")
                            .foregroundStyle(iconColor)
                    }
                }
                .padding(.leading, hasAnswered ? 10 : 18)
                .padding(.trailing, 18)
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1.5)
        )
        .foregroundStyle(textColor)
        .opacity(state == .dimmed ? 0.5 : 1)
    }

    private var flagButton: some View {
        Button(action: openFlag) {
            HStack(spacing: 4) {
                Text(country.flag)
                    .font(.title3)
                Image(systemName: "plus.magnifyingglass")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.leading, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Flag of \(country.name)")
        .accessibilityHint("Opens the flag full screen")
    }

    private var background: Color {
        switch state {
        case .correct: return .green.opacity(0.18)
        case .wrong: return .red.opacity(0.16)
        default: return Color(.secondarySystemBackground)
        }
    }

    private var borderColor: Color {
        switch state {
        case .correct: return .green
        case .wrong: return .red
        default: return .clear
        }
    }

    private var textColor: Color {
        switch state {
        case .correct: return .green
        case .wrong: return .red
        default: return .primary
        }
    }

    private var iconColor: Color {
        switch state {
        case .correct: return .green
        case .wrong: return .red
        default: return .secondary
        }
    }
}

#Preview {
    QuizView(game: QuizGame(), difficulty: .constant(.normal))
        .padding()
}
