import Foundation
import Observation

/// The looking-around side of Atlas mode: which continent is open and which place is lit up.
@MainActor
@Observable
final class MapExploreModel {
    /// The open continent, or nil while choosing one.
    private(set) var map: ContinentMap?
    private(set) var selected: Country?
    /// The lit-up landmark, while the map shows those.
    private(set) var selectedLandmark: Landmark?
    /// Counts the taps on places, so that tapping the same one again moves back to it.
    private(set) var selectionNumber = 0
    /// Whether the capital of the lit-up place was asked for while the names are hidden.
    private(set) var isCapitalRevealed = false

    func open(_ map: ContinentMap) {
        self.map = map
        selected = nil
        selectedLandmark = nil
        isCapitalRevealed = false
        selectionNumber = 0
    }

    /// Back to choosing a continent.
    func close() {
        map = nil
        selected = nil
        selectedLandmark = nil
        isCapitalRevealed = false
    }

    /// Lights up a country or territory, or none for a tap on the sea.
    func select(_ country: Country?) {
        selected = country
        isCapitalRevealed = false
        if country != nil { selectionNumber += 1 }
    }

    /// Lights up a landmark, or none for a tap beside them all.
    func select(landmark: Landmark?) {
        selectedLandmark = landmark
        if landmark != nil { selectionNumber += 1 }
    }

    func revealCapital() {
        isCapitalRevealed = selected != nil
    }
}
