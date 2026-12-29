import Foundation

/// What Atlas mode is about, both for looking around and for the quiz.
enum MapSubject: String, CaseIterable, Identifiable {
    /// The countries and territories themselves.
    case countries = "Countries"
    case capitals = "Capitals"
    /// Seas, rivers, lakes, mountains and deserts.
    case landmarks = "Landmarks"

    var id: String { rawValue }
}

extension Difficulty {
    /// What the difficulty means in Atlas mode.
    func caption(for subject: MapSubject) -> String {
        switch (subject, self) {
        case (.countries, _): mapCaption
        case (.capitals, .easy): "The better-known countries"
        case (.capitals, .normal): "Every country, with trickier choices"
        case (.capitals, .hard): "Every country, and you type the capital"
        case (.landmarks, .easy): "The most famous ones"
        case (.landmarks, .normal): "Every landmark on the map"
        case (.landmarks, .hard): "All of them, and you type the name"
        }
    }
}
