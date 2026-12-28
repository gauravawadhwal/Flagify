import Foundation

/// What Atlas mode is about, both for looking around and for the quiz.
enum MapSubject: String, CaseIterable, Identifiable {
    /// The countries and territories themselves.
    case countries = "Countries"
    case capitals = "Capitals"

    var id: String { rawValue }
}

extension Difficulty {
    /// What the difficulty means in Atlas mode.
    func caption(for subject: MapSubject) -> String {
        guard subject == .capitals else { return mapCaption }
        return switch self {
        case .easy: "The better-known countries"
        case .normal: "Every country, with trickier choices"
        case .hard: "Every country, and you type the capital"
        }
    }
}
