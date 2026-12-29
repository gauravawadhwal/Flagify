import SwiftUI

enum AppScreen: String, CaseIterable, Identifiable {
    case flags = "Flags"
    case voice = "Voice"
    case atlas = "Atlas"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .flags: "flag.fill"
        case .voice: "mic.fill"
        case .atlas: "globe"
        }
    }
    /// The colour behind the top of the screen.
    var wash: Color {
        switch self {
        case .flags: Color(.systemIndigo)
        case .voice: Color(.systemTeal)
        case .atlas: Color(.systemGreen)
        }
    }
}

/// Root screen: a tab for each mode. Owns the difficulty, which all three share, and the
/// games themselves, so scores last when you switch between them.
struct ContentView: View {
    @State private var screen: AppScreen = .flags
    @State private var difficulty: Difficulty = .normal
    @State private var quiz = QuizGame()
    @State private var audio = AudioQuizModel()
    @State private var mapQuiz = MapQuizModel()
    @State private var landmarkQuiz = LandmarkQuizModel()

    var body: some View {
        TabView(selection: $screen) {
            tab(.flags) { QuizView(game: quiz, difficulty: $difficulty) }
            tab(.voice) { AudioQuizView(model: audio, difficulty: $difficulty) }
            tab(.atlas) {
                MapQuizView(model: mapQuiz, landmarks: landmarkQuiz, isActive: screen == .atlas,
                            difficulty: $difficulty)
            }
        }
        // One accent for every mode, the same as the map's highlight.
        .tint(Color(.systemIndigo))
        .onChange(of: difficulty) { _, newValue in
            quiz.setDifficulty(newValue)
            audio.setDifficulty(newValue)
            mapQuiz.setDifficulty(newValue)
            landmarkQuiz.setDifficulty(newValue)
        }
        .onChange(of: screen) { _, newValue in
            // Don't keep the mic hot once you leave the voice screen.
            if newValue != .voice { audio.stop() }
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
