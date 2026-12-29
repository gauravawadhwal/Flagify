import SwiftUI

/// The landmarks game in Atlas mode: name each sea, river, lake, mountain range and desert as
/// it lights up.
struct LandmarkQuizView: View {
    let model: LandmarkQuizModel
    let map: ContinentMap
    let isActive: Bool
    @Binding var difficulty: Difficulty
    /// Back to choosing a continent.
    let pickContinent: () -> Void

    /// Naming the countries makes it easier, so it starts out on in Easy and off elsewhere.
    @AppStorage("namesCountriesInEasy") private var namesCountriesInEasy = true
    @AppStorage("namesCountries") private var namesCountries = false
    @State private var text = ""
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ZStack {
            if model.isFinished { summary } else { question }
        }
        .task(id: FocusCue(isActive: isActive, difficulty: model.difficulty, question: model.questionNumber)) {
            guard isActive, model.isTyped, model.target != nil else {
                isFieldFocused = false
                return
            }
            guard !isFieldFocused else { return }
            // The field can't take the keyboard until the list of difficulties has closed.
            try? await Task.sleep(for: .seconds(0.4))
            if !Task.isCancelled { isFieldFocused = true }
        }
        .task(id: model.wasCorrect) {
            // Right answers move on by themselves, with time to read the line about it.
            guard model.wasCorrect == true else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { advance() }
        }
        .onChange(of: isActive) { if !isActive { isFieldFocused = false } }
    }

    /// What decides whether the keyboard should come up.
    private struct FocusCue: Equatable {
        let isActive: Bool
        let difficulty: Difficulty
        let question: Int
    }

    private func advance() {
        text = ""
        withAnimation(.snappy) { model.next() }
    }

    private var showsCountries: Bool { model.difficulty == .easy ? namesCountriesInEasy : namesCountries }

    private var countriesButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.25)) {
                if model.difficulty == .easy { namesCountriesInEasy.toggle() } else { namesCountries.toggle() }
            }
        } label: {
            Label("Countries", systemImage: showsCountries ? "eye" : "eye.slash")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(showsCountries ? MapColors.highlight : Color.quietText)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(.regularMaterial, in: Capsule())
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // It has to leave room for the names: see `CountryHints.buttons`.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.leading, 8)
        .padding(.bottom, 5)
        .accessibilityLabel("Country names")
        .accessibilityValue(showsCountries ? "On" : "Off")
        .accessibilityHint("Names a few countries around the lit-up place")
        .accessibilityIdentifier("countriesButton")
    }

    private func layer(target: Landmark?) -> LandmarkLayer? {
        LandmarkMap.all[map.continent].map {
            LandmarkLayer(map: $0, pool: Set(model.pool.map(\.id)), marks: model.marks, target: target,
                          isAnswered: model.hasAnswered, showsCountries: showsCountries)
        }
    }

    private var question: some View {
        VStack(spacing: 12) {
            MapRoundHeader(title: map.continent.rawValue, filled: model.filledCount, total: model.pool.count,
                           difficulty: $difficulty, subject: .landmarks) {
                text = ""
                withAnimation(.snappy) { model.leave() }
            }
            ContinentMapView(map: map, pool: [], marks: [:], questionNumber: model.questionNumber, isActive: isActive,
                             landmarks: layer(target: model.target))
                // Tapping the map puts the keyboard away.
                .simultaneousGesture(TapGesture().onEnded { isFieldFocused = false })
                .overlay(alignment: .bottomLeading) { countriesButton }
            prompt
            if model.isTyped {
                MapTypedAnswer(placeholder: "Name", text: $text, wasCorrect: model.wasCorrect, isFocused: $isFieldFocused,
                               submit: model.submit, giveUp: model.giveUp, next: advance)
            } else {
                MapChoiceGrid {
                    ForEach(model.options) { landmark in
                        MapChoice(title: landmark.name, isAnswer: landmark == model.target,
                                  isPicked: landmark == model.selected, hasAnswered: model.hasAnswered) {
                            model.choose(landmark)
                        }
                    }
                }
                MapNextButton(action: advance)
                    .opacity(model.wasCorrect == false ? 1 : 0)
                    .disabled(model.wasCorrect != false)
            }
        }
        .padding(.bottom, 8)
    }

    private var prompt: some View {
        VStack(spacing: 2) {
            if let target = model.target {
                Group {
                    switch model.wasCorrect {
                    case true?: Text("\(target.name). Correct!").foregroundStyle(.green)
                    case false?: Text("It's \(target.nameInSentence)")
                    case nil: Text(target.kind.question)
                    }
                }
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("mapPrompt")
            }
            // Always there, so the map doesn't change size.
            Text(model.hasAnswered ? model.target?.fact ?? " " : " ")
                .font(.caption)
                .foregroundStyle(Color.quietText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityHidden(!model.hasAnswered)
                .accessibilityIdentifier("landmarkFact")
        }
    }

    private var summary: some View {
        MapRoundSummary(
            continent: map.continent, firstTryCount: model.firstTryCount, total: model.pool.count,
            neededMoreTries: model.neededMoreTries.map(\.name),
            playAgain: model.playAgain, explore: model.leave,
            pickContinent: {
                model.leave()
                pickContinent()
            }
        ) {
            ContinentMapView(map: map, pool: [], marks: [:], landmarks: layer(target: nil))
        }
    }
}
