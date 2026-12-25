import SwiftUI

/// A continent to look around on: tap a country or territory to see its name and flag, or
/// play the quiz from here.
struct MapExploreView: View {
    let map: ContinentMap
    let model: MapExploreModel
    /// What the quiz asks about at the chosen difficulty.
    let quizPool: [Country]
    let isActive: Bool
    @Binding var difficulty: Difficulty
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
                DifficultyButton(difficulty: $difficulty, caption: \.mapCaption)
            }
            ContinentMapView(
                map: map, pool: Set(map.places.map(\.code)), marks: [:],
                target: model.selected, questionNumber: model.selectionNumber, isActive: isActive,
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
            if let country = model.selected, country.flagImage == nil {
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
                .accessibilityLabel([country.fullName, country.territory?.status].compactMap { $0 }
                    .joined(separator: ", "))
                .accessibilityHint("Opens the flag full size")
                .accessibilityIdentifier("countryCard")
            } else {
                Label("Tap a place to see its name and flag", systemImage: "hand.tap")
                    .font(.subheadline)
                    .foregroundStyle(Color.quietText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 72)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func details(of country: Country) -> some View {
        HStack(spacing: 14) {
            if let flag = country.flagImage {
                Image(decorative: flag)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.35), radius: 1)  // An edge for white flags.
                    .frame(width: 72, height: 48)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(country.fullName)
                    .font(.title3.bold())
                    .lineLimit(country.isTerritory ? 1 : 2)
                    .minimumScaleFactor(0.6)
                if let territory = country.territory {
                    Text(territory.status)
                        .font(.caption)
                        .foregroundStyle(Color.quietText)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 0)
            if country.flagImage != nil {
                Image(systemName: "plus.magnifyingglass")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private var playButton: some View {
        let kind = quizPool.contains(where: \.isTerritory) ? "places" : "countries"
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
        .accessibilityHint("Names each place as it lights up")
        .accessibilityIdentifier("playButton")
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
