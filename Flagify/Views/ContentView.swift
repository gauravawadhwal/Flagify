import SwiftUI

enum AppScreen: String, CaseIterable, Identifiable {
    case practice = "Practice"
    case speak = "Speak"
    var id: String { rawValue }
    var icon: String { self == .practice ? "flag.fill" : "mic.fill" }
}

/// Root screen. Owns the global difficulty and the Practice/Speak switch (both at
/// the top), plus a shared background. Keeps both quiz views alive so scores
/// persist when toggling between them.
struct ContentView: View {
    @State private var screen: AppScreen = .practice
    @State private var difficulty: Difficulty = .normal
    @State private var quiz = QuizGame()
    @State private var audio = AudioQuizModel()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [tint.opacity(0.22), Color(.systemBackground)],
                startPoint: .top, endPoint: .center
            )
            .ignoresSafeArea()
            .animation(.snappy, value: screen)

            VStack(spacing: 14) {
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

                    Text(difficulty.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ZStack {
                    QuizView(game: quiz)
                        .opacity(screen == .practice ? 1 : 0)
                        .allowsHitTesting(screen == .practice)
                    AudioQuizView(model: audio)
                        .opacity(screen == .speak ? 1 : 0)
                        .allowsHitTesting(screen == .speak)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .onChange(of: difficulty) { _, newValue in
            quiz.setDifficulty(newValue)
            audio.setDifficulty(newValue)
        }
        .onChange(of: screen) { _, newValue in
            // Don't keep the mic hot once you leave the voice screen.
            if newValue != .speak { audio.stop() }
        }
    }

    private var tint: Color {
        screen == .practice ? Color(.systemIndigo) : Color(.systemTeal)
    }
}

#Preview {
    ContentView()
}
