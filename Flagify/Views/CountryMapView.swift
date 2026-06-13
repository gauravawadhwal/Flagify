import SwiftUI
import MapKit

/// A sheet that shows where a country is on a world map, with a labeled marker.
struct CountryMapView: View {
    let country: Country
    @Environment(\.dismiss) private var dismiss
    @State private var position: MapCameraPosition

    init(country: Country) {
        self.country = country
        let center = CLLocationCoordinate2D(latitude: country.latitude, longitude: country.longitude)
        let region = MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: 35, longitudeDelta: 35)
        )
        _position = State(initialValue: .region(region))
    }

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: country.latitude, longitude: country.longitude)
    }

    var body: some View {
        NavigationStack {
            Map(position: $position) {
                Marker(country.name, coordinate: coordinate)
                    .tint(.indigo)
            }
            .navigationTitle("\(country.flag)  \(country.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    CountryMapView(country: Country.all.first { $0.name == "Japan" }!)
}
