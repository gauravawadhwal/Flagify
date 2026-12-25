import SwiftUI

/// A continent to look around on: tap a country or territory to see its name, flag and
/// capital, or play the quiz from here.
struct MapExploreView: View {
    let map: ContinentMap
    let model: MapExploreModel
    /// What the quiz asks about at the chosen difficulty.
    let quizPool: [Country]
    let isActive: Bool
    @Binding var difficulty: Difficulty
    /// Chooses what the map shows as well as what the quiz asks.
    @Binding var subject: MapSubject
    let play: () -> Void
    let close: () -> Void

    /// Hiding the names turns the map into a test.
    @AppStorage("showsCountryNames") private var showsNames = true
    /// When set, shows that flag full screen.
    @State private var openFlag: FlagDetail?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                MapBackButton(title: map.continent.rawValue, hint: "Goes back to the continents", action: close)
                Spacer()
                DifficultyButton(difficulty: $difficulty, caption: { $0.caption(for: subject) })
            }
            subjectPicker
            ContinentMapView(
                map: map, pool: Set(map.places.map(\.code)), marks: [:],
                target: model.selected, questionNumber: model.selectionNumber, isActive: isActive,
                capitals: CapitalMarks(showsAll: subject == .capitals, namesTarget: !hidesCapital),
                atlas: .init(showsNames: showsNames) { country in
                    withAnimation(.snappy) { model.select(country) }
                }
            )
            card
            HStack(spacing: 10) {
                playButton
                namesButton
            }
        }
        .padding(.bottom, 8)
        .fullScreenCover(item: $openFlag) { detail in
            FlagDetailView(detail: detail)
        }
    }

    private var subjectPicker: some View {
        Picker("Show", selection: $subject.animation(.snappy)) {
            ForEach(MapSubject.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("subjectPicker")
    }

    /// Whether the capital of the lit-up place is still a question.
    private var hidesCapital: Bool {
        subject == .capitals && !showsNames && !model.isCapitalRevealed && model.selected?.capital != nil
    }

    private var namesButton: some View {
        Toggle(isOn: $showsNames) {
            Label("Names", systemImage: showsNames ? "eye" : "eye.slash")
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .fixedSize()
                .padding(.vertical, 8)
        }
        .toggleStyle(.button)
        .buttonStyle(.bordered)
        .tint(MapColors.highlight)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityHint("Shows or hides the names on the map")
        .accessibilityIdentifier("namesButton")
    }

    /// The lit-up place. Always the same height, so the map doesn't change size.
    private var card: some View {
        ZStack {
            if let country = model.selected, hidesCapital {
                Button {
                    withAnimation(.snappy) { model.revealCapital() }
                } label: {
                    details(of: country)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(country.fullName)
                .accessibilityHint("Shows the capital")
                .accessibilityIdentifier("countryCard")
            } else if let country = model.selected, country.flagImage == nil {
                details(of: country)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("countryCard")
            } else if let country = model.selected {
                Button {
                    openFlag = FlagDetail(country: country, revealsName: true)
                } label: {
                    details(of: country)
                }
                .buttonStyle(.plain)
                .accessibilityLabel([country.fullName, country.capital.map { "capital \($0.name)" }, remark(on: country)]
                    .compactMap { $0 }.joined(separator: ", "))
                .accessibilityHint("Opens the flag full size")
                .accessibilityIdentifier("countryCard")
            } else {
                Label(subject == .capitals ? "Tap a place to see its capital" : "Tap a place to see its name and flag", systemImage: "hand.tap")
                    .font(.subheadline)
                    .foregroundStyle(Color.quietText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 92)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func details(of country: Country) -> some View {
        HStack(spacing: 14) {
            if let flag = country.flagImage {
                Image(decorative: flag)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.35), radius: 1)  // An edge for white flags.
                    .overlay(alignment: .bottomTrailing) {
                        if !hidesCapital { enlargeBadge }
                    }
                    .frame(width: 72, height: 48)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(country.fullName)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if hidesCapital {
                    Text("Capital? Tap to check")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MapColors.highlight)
                } else {
                    if let capital = country.capital {
                        Label(capital.name, systemImage: "star.fill")
                            .labelStyle(CapitalLabelStyle())
                    }
                    if let remark = remark(on: country) {
                        Text(remark)
                            .font(.caption)
                            .foregroundStyle(Color.quietText)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
            // The words get all the room beside the flag: a small iPhone needs it.
            .frame(maxWidth: .infinity, alignment: .leading)
            // The card keeps its height, so the largest text sizes have to stop somewhere.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    /// Sits on the flag's corner to show that it opens full size.
    private var enlargeBadge: some View {
        Image(systemName: "plus.magnifyingglass")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(4)
            .background(.regularMaterial, in: Circle())
            .offset(x: 5, y: 5)
    }

    /// How a territory is governed, or what is unusual about a capital.
    private func remark(on country: Country) -> String? {
        let status = country.territory?.status, note = country.capital?.note
        return subject == .capitals ? note ?? status : status ?? note
    }

    private var playButton: some View {
        let kind = subject == .capitals ? "capitals"
            : quizPool.contains(where: \.isTerritory) ? "places" : "countries"
        return Button(action: play) {
            Label("Play \(quizPool.count) \(kind)", systemImage: "play.fill")
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .tint(MapColors.highlight)
        .accessibilityHint(subject == .capitals ? "Asks for the capital of each country" : "Names each place as it lights up")
        .accessibilityIdentifier("playButton")
    }
}

/// A small star before the capital's name, as on the map.
private struct CapitalLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(MapColors.highlight)
    }
}

/// The continent's name, as the way back.
struct MapBackButton: View {
    let title: String
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "chevron.left")
                .font(.title3.bold())
        }
        .foregroundStyle(.primary)
        .accessibilityHint(hint)
    }
}
