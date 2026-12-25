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
    /// The colour behind the top of the screen.
    var wash: Color {
        switch self {
        case .practice: Color(.systemIndigo)
        case .speak: Color(.systemTeal)
        case .map: Color(.systemGreen)
        }
    }
}

/// Root screen: a tab for each mode. Owns the difficulty, which all three share, and the
/// games themselves, so scores last when you switch between them.
struct ContentView: View {
    @State private var screen: AppScreen = .practice
    @State private var difficulty: Difficulty = .normal
    @State private var quiz = QuizGame()
    @State private var audio = AudioQuizModel()
    @State private var mapQuiz = MapQuizModel()

    var body: some View {
        TabView(selection: $screen) {
            tab(.practice) { QuizView(game: quiz, difficulty: $difficulty) }
            tab(.speak) { AudioQuizView(model: audio, difficulty: $difficulty) }
            tab(.map) {
                MapQuizView(model: mapQuiz, isActive: screen == .map, difficulty: $difficulty)
            }
        }
        // One accent for every mode, the same as the map's highlight.
        .tint(Color(.systemIndigo))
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

    private func tab<Content: View>(_ page: AppScreen, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                LinearGradient(
                    colors: [page.wash.opacity(0.22), Color(.systemBackground)],
                    startPoint: .top, endPoint: .center
                )
                .ignoresSafeArea()
            }
            .tabItem { Label(page.rawValue, systemImage: page.icon) }
            .tag(page)
    }
}

#Preview {
    ContentView()
}
