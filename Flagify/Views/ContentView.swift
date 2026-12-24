import SwiftUI

enum AppScreen: String, CaseIterable, Identifiable {
    case practice = "Practice"
    case speak = "Speak"
    case map = "Map"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .practice: "flag.fill"
        case .speak: "mic.fill"
        case .map: "globe"
        }
    }
}

/// Root screen. Owns the global difficulty and the Practice/Speak/Map switch (both at
/// the top), plus a shared background. Keeps every quiz view alive so scores
/// persist when toggling between them.
struct ContentView: View {
    @State private var screen: AppScreen = .practice
    @State private var difficulty: Difficulty = .normal
    @State private var quiz = QuizGame()
    @State private var audio = AudioQuizModel()
    @State private var mapQuiz = MapQuizModel()
    @State private var isTypingOnMap = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [tint.opacity(0.22), Color(.systemBackground)],
                startPoint: .top, endPoint: .center
            )
            .ignoresSafeArea()
            .animation(.snappy, value: screen)

            VStack(spacing: 14) {
                // While typing on the map, the keyboard needs this space.
                if !isTypingOnMap {
                    controls
                }

                ZStack {
                    QuizView(game: quiz)
                        .opacity(screen == .practice ? 1 : 0)
                        .allowsHitTesting(screen == .practice)
                    AudioQuizView(model: audio)
                        .opacity(screen == .speak ? 1 : 0)
                        .allowsHitTesting(screen == .speak)
                    MapQuizView(model: mapQuiz, isActive: screen == .map, isTyping: $isTypingOnMap)
                        .opacity(screen == .map ? 1 : 0)
                        .allowsHitTesting(screen == .map)
                }
                // The hidden quizzes need more height than the keyboard leaves, so on the map
                // screen don't let them push the layout off both ends.
                .frame(maxWidth: .infinity, minHeight: screen == .map ? 0 : nil, maxHeight: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .onChange(of: difficulty) { _, newValue in
            quiz.setDifficulty(newValue)
            audio.setDifficulty(newValue)
            mapQuiz.setDifficulty(newValue)
        }
        .onChange(of: screen) { _, newValue in
            // Don't keep the mic hot once you leave the voice screen.
            if newValue != .speak { audio.stop() }
        }
    }

    @ViewBuilder private var controls: some View {
        Picker("Mode", selection: $screen) {
            ForEach(AppScreen.allCases) { s in
                Label(s.rawValue, systemImage: s.icon).tag(s)
            }
        }
        .pickerStyle(.segmented)

        VStack(spacing: 4) {
            Picker("Difficulty", selection: $difficulty) {
                ForEach(Difficulty.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            Text(screen == .map ? difficulty.mapCaption : difficulty.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var tint: Color {
        switch screen {
        case .practice: Color(.systemIndigo)
        case .speak: Color(.systemTeal)
        case .map: Color(.systemGreen)
        }
    }
}

#Preview {
    ContentView()
}
