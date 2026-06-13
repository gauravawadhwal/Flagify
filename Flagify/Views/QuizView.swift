import SwiftUI

/// The main game screen: a flag, four multiple-choice answers, and a running score.
struct QuizView: View {
    @State private var game = QuizGame()
    /// When set, presents a map sheet for the tapped country.
    @State private var mapCountry: Country?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(.systemIndigo).opacity(0.25), Color(.systemBackground)],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                header
                modePicker
                flagCard
                optionsList
                Spacer(minLength: 0)
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .sheet(item: $mapCountry) { country in
            CountryMapView(country: country)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Flagify")
                    .font(.largeTitle.bold())
                Text("Question \(game.questionNumber)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(game.score)")
                    .font(.title.bold())
                    .foregroundStyle(.indigo)
                    .contentTransition(.numericText())
                Text("Score")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Mode

    private var modePicker: some View {
        VStack(spacing: 6) {
            Picker("Mode", selection: Binding(
                get: { game.mode },
                set: { newMode in withAnimation(.snappy) { game.mode = newMode } }
            )) {
                ForEach(GameMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(game.mode.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Flag

    private var flagCard: some View {
        Image(game.answer.code)
            .resizable()
            .scaledToFit()
            .padding(20)
            .frame(maxWidth: .infinity)
            .frame(height: 200)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(.white.opacity(0.4), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
            .id(game.answer)
            .transition(.scale.combined(with: .opacity))
    }

    // MARK: - Options

    private var optionsList: some View {
        VStack(spacing: 12) {
            ForEach(game.options) { country in
                OptionButton(
                    country: country,
                    state: state(for: country),
                    showMapHint: game.hasAnswered
                ) {
                    if game.hasAnswered {
                        // After answering, tapping any name opens its location on the map.
                        mapCountry = country
                    } else {
                        withAnimation(.snappy) { game.select(country) }
                    }
                }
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

    private var footer: some View {
        VStack(spacing: 10) {
            if game.hasAnswered {
                Text(game.pickedCorrectly ? "Correct! 🎉" : "It was \(game.answer.flag) \(game.answer.name)")
                    .font(.headline)
                    .foregroundStyle(game.pickedCorrectly ? .green : .primary)
                Text("Tap a country name to see it on the map")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button {
                    withAnimation(.snappy) { game.next() }
                } label: {
                    Text("Next Flag")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            } else {
                Text("Which country is this?")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 8)
        .animation(.snappy, value: game.hasAnswered)
    }
}

/// A single multiple-choice answer button that recolors based on the quiz state.
private struct OptionButton: View {
    enum State { case idle, correct, wrong, dimmed }

    let country: Country
    let state: State
    let showMapHint: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if showMapHint {
                    Text(country.flag)
                        .font(.title3)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(country.name)
                    .font(.body.weight(.medium))
                Spacer()
                if showMapHint {
                    Image(systemName: state == .correct ? "checkmark.circle.fill"
                        : state == .wrong ? "xmark.circle.fill" : "map")
                        .foregroundStyle(iconColor)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1.5)
            )
            .foregroundStyle(textColor)
            .opacity(state == .dimmed ? 0.5 : 1)
        }
        .buttonStyle(.plain)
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
    QuizView()
}
