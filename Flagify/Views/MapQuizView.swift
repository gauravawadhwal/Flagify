import SwiftUI

/// Atlas mode: choose a continent, look around on it, then name each country and territory as
/// it lights up, or its capital.
/// Rendered inside `ContentView`, which supplies the background and the tabs.
struct MapQuizView: View {
    let model: MapQuizModel
    /// The same for landmarks, which have a game of their own.
    let landmarks: LandmarkQuizModel
    /// Whether Atlas mode is on screen. The outlines are loaded the first time it is.
    let isActive: Bool
    @Binding var difficulty: Difficulty

    @AppStorage("mapSubject") private var subject: MapSubject = .countries
    @State private var maps: [Continent: ContinentMap] = [:]
    /// Keeps the continent open behind the quiz, to come back to.
    @State private var explore = MapExploreModel()
    @State private var text = ""
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ZStack {
            if let map = landmarks.map {
                LandmarkQuizView(model: landmarks, map: map, isActive: isActive, difficulty: $difficulty,
                                 pickContinent: { explore.close() })
            } else if let map = model.map {
                if model.isFinished {
                    summary(map)
                } else {
                    question(map)
                }
            } else if let map = explore.map {
                MapExploreView(
                    map: map, model: explore,
                    quizPool: MapQuizModel.pool(on: map, about: subject, difficulty: model.difficulty),
                    isActive: isActive, difficulty: $difficulty, subject: $subject,
                    play: { play(map) },
                    close: { withAnimation(.snappy) { explore.close() } }
                )
            } else {
                continentPicker
            }
        }
        .task(id: isActive) {
            guard isActive, maps.isEmpty else { return }
            maps = await Task.detached(priority: .userInitiated) {
                _ = LandmarkMap.all  // Ready before anyone switches to them.
                return ContinentMap.loadAll()
            }.value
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
            // Right answers move on by themselves; after a miss there is a name to read first.
            guard model.wasCorrect == true else { return }
            try? await Task.sleep(for: .seconds(capitalRemark == nil ? 1 : 2.5))
            if !Task.isCancelled { advance() }
        }
        .onChange(of: isActive) { if !isActive { isFieldFocused = false } }
    }

    private func play(_ map: ContinentMap) {
        withAnimation(.snappy) {
            if subject == .landmarks { landmarks.start(map) } else { model.start(map, about: subject) }
        }
    }

    private func advance() {
        text = ""
        withAnimation(.snappy) { model.next() }
    }

    /// What decides whether the keyboard should come up.
    private struct FocusCue: Equatable {
        let isActive: Bool
        let difficulty: Difficulty
        let question: Int
    }

    // MARK: - Choosing a continent

    private var continentPicker: some View {
        // The largest outlines that leave every tile clear of the tab bar. With very large
        // text none do, and it scrolls.
        ViewThatFits(in: .vertical) {
            ForEach([116, 92, 76, 62, 50] as [CGFloat], id: \.self) { height in
                continents(outlineHeight: height)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            ScrollView { continents(outlineHeight: 92) }
                .scrollIndicators(.hidden)
        }
    }

    private func continents(outlineHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            GameHeader(
                title: "Pick a continent", subtitle: "Look around, then name every place",
                difficulty: $difficulty, caption: { $0.caption(for: subject) }
            )
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(Continent.allCases) { continent in
                    Button {
                        if let map = maps[continent] {
                            withAnimation(.snappy) { explore.open(map) }
                        }
                    } label: {
                        tile(continent, outlineHeight: outlineHeight)
                    }
                    .buttonStyle(.plain)
                    .disabled(maps.isEmpty)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func tile(_ continent: Continent, outlineHeight: CGFloat) -> some View {
        VStack(spacing: 6) {
            Group {
                if let map = maps[continent] {
                    ContinentSilhouette(map: map)
                        .fill(MapColors.highlight.gradient)
                        .aspectRatio(map.size, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: outlineHeight)
            Text(continent.rawValue).font(.headline)
            Text(maps[continent].map(counts) ?? " \n ")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.quietText)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func counts(_ map: ContinentMap) -> String {
        "\(map.countryCount) countries\n\(map.territoryCount) territories"
    }

    // MARK: - Playing

    private func question(_ map: ContinentMap) -> some View {
        VStack(spacing: 12) {
            header(map)
            ContinentMapView(
                map: map, pool: Set(model.pool.map(\.code)), marks: model.marks,
                target: model.target, questionNumber: model.questionNumber,
                isAnswered: model.hasAnswered, isActive: isActive,
                capitals: CapitalMarks(showsTarget: model.subject == .capitals && model.hasAnswered)
            )
            // Tapping the map puts the keyboard away.
            .simultaneousGesture(TapGesture().onEnded { isFieldFocused = false })
            prompt
            if model.isTyped {
                typedAnswer
            } else {
                if model.subject == .capitals { cityChoices } else { choices }
                MapNextButton(action: advance)
                    .opacity(model.wasCorrect == false ? 1 : 0)
                    .disabled(model.wasCorrect != false)
            }
        }
        .padding(.bottom, 8)
    }

    private func header(_ map: ContinentMap) -> some View {
        MapRoundHeader(title: map.continent.rawValue, filled: model.filledCount, total: model.pool.count,
                       difficulty: $difficulty, subject: subject) {
            text = ""
            withAnimation(.snappy) { model.leave() }
        }
    }

    @ViewBuilder
    private var prompt: some View {
        if model.subject == .capitals { capitalPrompt } else { placePrompt }
    }

    private var capitalPrompt: some View {
        VStack(spacing: 2) {
            HStack(spacing: 10) {
                if let flag = model.target?.flagImage {
                    Image(decorative: flag)
                        .resizable()
                        .scaledToFit()
                        .shadow(color: .black.opacity(0.35), radius: 1)  // An edge for white flags.
                        .frame(maxWidth: 48, maxHeight: 28)
                }
                capitalQuestion
                    .font(.headline)
                    .accessibilityIdentifier("mapPrompt")
            }
            .frame(height: 30)
            // Always there, so the map doesn't change size.
            Text(capitalRemark ?? " ")
                .font(.caption)
                .foregroundStyle(Color.quietText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityHidden(capitalRemark == nil)
                .accessibilityIdentifier("capitalRemark")
        }
    }

    @ViewBuilder
    private var capitalQuestion: some View {
        if let target = model.target, let capital = target.capital {
            switch model.wasCorrect {
            case true?:
                Text("\(capital.name). Correct!").foregroundStyle(.green)
                    .lineLimit(1).minimumScaleFactor(0.7)
            case false?:
                Text("It's \(capital.name)")
                    .lineLimit(1).minimumScaleFactor(0.7)
            case nil:
                ViewThatFits(in: .horizontal) {
                    Text("What's the capital of \(target.name)?").lineLimit(1)
                    Text("Capital of \(target.name)?").lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
    }

    /// Something worth knowing about the answer, once it's there.
    private var capitalRemark: String? {
        guard model.subject == .capitals, model.hasAnswered, let capital = model.target?.capital else { return nil }
        if model.pickedBigCity, let city = capital.bigCity { return "\(city) is a big city, but not the capital" }
        return capital.note
    }

    private var placePrompt: some View {
        VStack(spacing: 2) {
            questionText
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("mapPrompt")
            if model.hasTerritories {
                // Always there, so the map doesn't change size.
                Text(territoryNote)
                    .font(.caption)
                    .foregroundStyle(Color.quietText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("territoryNote")
            }
        }
    }

    /// Says that territories aren't countries, then what the answer is if it was one.
    private var territoryNote: String {
        if model.hasAnswered, let status = model.target?.territory?.status { return status }
        return model.isTyped ? "Some are territories, not countries. The name is enough."
            : "Names with brackets are territories, not countries"
    }

    private var questionText: some View {
        Group {
            switch (model.wasCorrect, model.target) {
            case (true?, let target?):
                Text("\(target.flagAndName). Correct!").foregroundStyle(.green)
            case (false?, let target?):
                Text("It's \(target.flagAndName)")
            default:
                Text(model.hasTerritories ? "Which place is lit up?" : "Which country is lit up?")
            }
        }
    }

    private var choices: some View {
        MapChoiceGrid {
            ForEach(model.options) { country in
                MapChoice(title: country.fullName, isAnswer: country == model.target, isPicked: country == model.selected,
                          hasAnswered: model.hasAnswered) {
                    model.choose(country)
                }
            }
        }
    }

    private var cityChoices: some View {
        MapChoiceGrid {
            ForEach(model.cityOptions, id: \.self) { city in
                MapChoice(title: city, isAnswer: city == model.target?.capital?.name, isPicked: city == model.selectedCity,
                          hasAnswered: model.hasAnswered) {
                    model.choose(city: city)
                }
            }
        }
    }

    private var typedAnswer: some View {
        MapTypedAnswer(placeholder: model.subject == .capitals ? "Capital" : "Name", text: $text,
                       wasCorrect: model.wasCorrect, isFocused: $isFieldFocused,
                       submit: model.submit, giveUp: model.giveUp, next: advance)
    }

    // MARK: - Finished

    /// The flag with the name that was asked for.
    private func answer(for country: Country) -> String {
        guard model.subject == .capitals, let capital = country.capital else { return country.flagAndName }
        return "\(country.flag) \(capital.name)"
    }

    private func summary(_ map: ContinentMap) -> some View {
        MapRoundSummary(
            continent: map.continent, firstTryCount: model.firstTryCount, total: model.pool.count,
            neededMoreTries: model.neededMoreTries.map(answer),
            playAgain: model.playAgain, explore: model.leave,
            pickContinent: {
                model.leave()
                explore.close()
            }
        ) {
            ContinentMapView(map: map, pool: Set(model.pool.map(\.code)), marks: model.marks)
        }
    }
}

/// The whole continent as one shape, for the picker.
private struct ContinentSilhouette: Shape {
    let map: ContinentMap

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / map.size.width, rect.height / map.size.height)
        let transform = CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: rect.midX - map.size.width * scale / 2,
            ty: rect.midY - map.size.height * scale / 2
        )
        var path = Path()
        for shape in map.shapes.values { path.addPath(shape.path, transform: transform) }
        return path
    }
}

#Preview {
    MapQuizView(model: MapQuizModel(), landmarks: LandmarkQuizModel(), isActive: true, difficulty: .constant(.normal))
        .padding()
}
