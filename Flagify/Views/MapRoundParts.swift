import SwiftUI

// The pieces that the games in Atlas mode share.

/// The way out of a round, the difficulty, and how full the map is.
struct MapRoundHeader: View {
    let title: String
    let filled: Int
    let total: Int
    @Binding var difficulty: Difficulty
    let subject: MapSubject
    let leave: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                MapBackButton(title: title, hint: "Ends the round and goes back to the map", action: leave)
                Spacer()
                DifficultyButton(difficulty: $difficulty, caption: { $0.caption(for: subject) })
            }
            HStack(spacing: 10) {
                ProgressView(value: Double(filled), total: Double(max(total, 1)))
                    .tint(MapColors.highlight)
                Text("\(filled) of \(total)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(MapColors.highlight)
                    .contentTransition(.numericText())
            }
        }
    }
}

/// Four answers to choose from.
struct MapChoiceGrid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) { content }
    }
}

struct MapChoice: View {
    let title: String
    let isAnswer: Bool
    let isPicked: Bool
    let hasAnswered: Bool
    let pick: () -> Void

    var body: some View {
        let color: Color = !hasAnswered ? .clear : isAnswer ? .green : isPicked ? .red : .clear
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button {
            withAnimation(.snappy) { pick() }
        } label: {
            Text(title)
                .font(.body.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(color.opacity(0.18), in: shape)
                .background(Color(.secondarySystemBackground), in: shape)
                .overlay(shape.strokeBorder(color, lineWidth: 1.5))
                .opacity(hasAnswered && !isAnswer && !isPicked ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!hasAnswered)
    }
}

/// Goes on after a miss.
struct MapNextButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Next")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .tint(MapColors.highlight)
    }
}

/// The text field of Hard, with a button to see the answer.
struct MapTypedAnswer: View {
    let placeholder: String
    @Binding var text: String
    let wasCorrect: Bool?
    var isFocused: FocusState<Bool>.Binding
    let submit: (String) -> Void
    let giveUp: () -> Void
    let next: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(wasCorrect == nil ? .done : .next)
                .focused(isFocused)
                .onSubmit(submitTyped)
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityIdentifier("countryField")

            Button {
                if wasCorrect == false {
                    next()
                } else {
                    withAnimation(.snappy) { giveUp() }
                }
            } label: {
                Text(wasCorrect == false ? "Next" : "Show me")
                    .font(.headline)
                    .frame(height: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(wasCorrect == false ? MapColors.highlight : Color(.systemGray))
            .disabled(wasCorrect == true)
        }
    }

    private func submitTyped() {
        if wasCorrect == false {
            next()
        } else if !text.trimmingCharacters(in: .whitespaces).isEmpty {
            withAnimation(.snappy) { submit(text) }
        }
        isFocused.wrappedValue = true  // Return would otherwise close the keyboard.
    }
}

/// The end of a round: the filled-in map, and what needed another try.
struct MapRoundSummary<FilledMap: View>: View {
    let continent: Continent
    let firstTryCount: Int
    let total: Int
    let neededMoreTries: [String]
    let playAgain: () -> Void
    let explore: () -> Void
    let pickContinent: () -> Void
    @ViewBuilder let map: FilledMap

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text("\(continent.rawValue) complete! 🎉").font(.title2.bold())
                Text("\(firstTryCount) of \(total) right first time")
                    .foregroundStyle(Color.quietText)
            }
            map

            if !neededMoreTries.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Needed another try", systemImage: "circle.fill")
                        .font(.subheadline.bold())
                        .labelStyle(SwatchLabelStyle(color: MapColors.color(for: .later)))
                    ScrollView {
                        Text(neededMoreTries.map(unbroken).joined(separator: "   "))
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 90)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                withAnimation(.snappy) { playAgain() }
            } label: {
                Text("Play again")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(MapColors.highlight)

            HStack {
                Button("Explore the map") {
                    withAnimation(.snappy) { explore() }
                }
                Spacer()
                Button("Other continents") {
                    withAnimation(.snappy) { pickContinent() }
                }
            }
            .font(.headline)
            .tint(MapColors.highlight)
        }
        .padding(.bottom, 8)
    }
}

/// With non-breaking spaces, so a list only wraps between names.
private func unbroken(_ name: String) -> String {
    name.replacingOccurrences(of: " ", with: "\u{00A0}")
}

/// A coloured dot before the title, matching the colour on the map.
private struct SwatchLabelStyle: LabelStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(color).imageScale(.small)
            configuration.title
        }
    }
}
