import Foundation
import Observation

/// The atlas side of Map mode: which continent is open and which place is lit up.
@MainActor
@Observable
final class MapExploreModel {
    /// The open continent, or nil while choosing one.
    private(set) var map: ContinentMap?
    private(set) var selected: Country?
    /// Counts the taps on places, so that tapping the same one again moves back to it.
    private(set) var selectionNumber = 0

    func open(_ map: ContinentMap) {
        self.map = map
        selected = nil
        selectionNumber = 0
    }

    /// Back to choosing a continent.
    func close() {
        map = nil
        selected = nil
    }

    /// Lights up a country or territory, or none for a tap on the sea.
    func select(_ country: Country?) {
        selected = country
        if country != nil { selectionNumber += 1 }
    }
}
