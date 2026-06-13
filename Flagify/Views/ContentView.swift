import SwiftUI

/// Root screen: a tab bar switching between the tap-to-answer quiz and the
/// hands-free voice quiz.
struct ContentView: View {
    var body: some View {
        TabView {
            QuizView()
                .tabItem { Label("Practice", systemImage: "flag.fill") }
            AudioQuizView()
                .tabItem { Label("Speak", systemImage: "mic.fill") }
        }
    }
}

#Preview {
    ContentView()
}
