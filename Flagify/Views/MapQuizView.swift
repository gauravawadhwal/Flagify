import SwiftUI

/// Atlas mode: choose a continent, look around on it, then name each country and territory as
/// it lights up, or its capital.
/// Rendered inside `ContentView`, which supplies the background and the tabs.
struct MapQuizView: View {
    let model: MapQuizModel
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
            if let map = model.map {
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
                    play: { withAnimation(.snappy) { model.start(map, about: subject) } },
                    close: { withAnimation(.snappy) { explore.close() } }
                )
            } else {
                continentPicker
            }
        }
        .task(id: isActive) {
            guard isActive, maps.isEmpty else { return }
            maps = await Task.detached(priority: .userInitiated) { ContinentMap.loadAll() }.value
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
                nextButton
                    .opacity(model.wasCorrect == false ? 1 : 0)
                    .disabled(model.wasCorrect != false)
            }
        }
        .padding(.bottom, 8)
    }

    private func header(_ map: ContinentMap) -> some View {
        VStack(spacing: 8) {
            HStack {
                MapBackButton(title: map.continent.rawValue, hint: "Ends the round and goes back to the map") {
                    text = ""
                    withAnimation(.snappy) { model.leave() }
                }
                Spacer()
                DifficultyButton(difficulty: $difficulty, caption: { $0.caption(for: subject) })
            }
            HStack(spacing: 10) {
                ProgressView(value: Double(model.filledCount), total: Double(max(model.pool.count, 1)))
                    .tint(MapColors.highlight)
                Text("\(model.filledCount) of \(model.pool.count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(MapColors.highlight)
                    .contentTransition(.numericText())
            }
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
        choiceGrid {
            ForEach(model.options) { country in
                choice(country.fullName, isAnswer: country == model.target, isPicked: country == model.selected) {
                    model.choose(country)
                }
            }
        }
    }

    private var cityChoices: some View {
        choiceGrid {
            ForEach(model.cityOptions, id: \.self) { city in
                choice(city, isAnswer: city == model.target?.capital?.name, isPicked: city == model.selectedCity) {
                    model.choose(city: city)
                }
            }
        }
    }

    private func choiceGrid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10, content: content)
    }

    private func choice(_ title: String, isAnswer: Bool, isPicked: Bool, pick: @escaping () -> Void) -> some View {
        let color: Color = !model.hasAnswered ? .clear : isAnswer ? .green : isPicked ? .red : .clear
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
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
                .opacity(model.hasAnswered && !isAnswer && !isPicked ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!model.hasAnswered)
    }

    private var nextButton: some View {
        Button(action: advance) {
            Text("Next")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .tint(MapColors.highlight)
    }

    private var typedAnswer: some View {
        HStack(spacing: 10) {
            TextField(model.subject == .capitals ? "Capital" : "Name", text: $text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(model.hasAnswered ? .next : .done)
                .focused($isFieldFocused)
                .onSubmit(submitTyped)
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityIdentifier("countryField")

            Button {
                if model.wasCorrect == false {
                    advance()
                } else {
                    withAnimation(.snappy) { model.giveUp() }
                }
            } label: {
                Text(model.wasCorrect == false ? "Next" : "Show me")
                    .font(.headline)
                    .frame(height: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.wasCorrect == false ? MapColors.highlight : Color(.systemGray))
            .disabled(model.wasCorrect == true)
        }
    }

    private func submitTyped() {
        if model.wasCorrect == false {
            advance()
        } else if !text.trimmingCharacters(in: .whitespaces).isEmpty {
            withAnimation(.snappy) { model.submit(text) }
        }
        isFieldFocused = true  // Return would otherwise close the keyboard.
    }

    // MARK: - Finished

    /// The flag with the name that was asked for.
    private func answer(for country: Country) -> String {
        guard model.subject == .capitals, let capital = country.capital else { return country.flagAndName }
        return "\(country.flag) \(capital.name)"
    }

    private func summary(_ map: ContinentMap) -> some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text("\(map.continent.rawValue) complete! 🎉").font(.title2.bold())
                Text("\(model.firstTryCount) of \(model.pool.count) right first time")
                    .foregroundStyle(Color.quietText)
            }
            ContinentMapView(map: map, pool: Set(model.pool.map(\.code)), marks: model.marks)

            if !model.neededMoreTries.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Needed another try", systemImage: "circle.fill")
                        .font(.subheadline.bold())
                        .labelStyle(SwatchLabelStyle(color: MapColors.color(for: .later)))
                    ScrollView {
                        Text(model.neededMoreTries.map { unbroken(answer(for: $0)) }.joined(separator: "   "))
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 90)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                withAnimation(.snappy) { model.playAgain() }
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
                    withAnimation(.snappy) { model.leave() }
                }
                Spacer()
                Button("Other continents") {
                    withAnimation(.snappy) {
                        model.leave()
                        explore.close()
                    }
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
    MapQuizView(model: MapQuizModel(), isActive: true, difficulty: .constant(.normal))
        .padding()
}
