import Foundation
import MapKit

/// A real provider adapter, gated off by default. Query text is sent to Apple only
/// after the caller explicitly enables the capability and the user submits search.
/// Does not request the user's current location or location permission.
@MainActor final class PublishingMapKitAdapter: PublishingPlaceSearching {
    private let enabled: Bool
    private let region: MKCoordinateRegion?
    init(enabled: Bool = false, region: MKCoordinateRegion? = nil) { self.enabled = enabled; self.region = region }
    /// fix-1128b-social #26: read by the drop-pin reverse geocoder.
    var isEnabled: Bool { enabled }
    func search(_ query: String) async throws -> [PublishingPlace] {
        try await searchWithCountry(query).map(\.place)
    }

    /// The same search, with each map item's placemark country (`isoCountryCode`, nil when Apple gives none) and
    /// zone (`MKMapItem.timeZone`, nil when Apple gives none). Coordinates are exactly the map item's; nothing is converted.
    func searchWithCountry(_ query: String) async throws -> [(place: PublishingPlace, countryCode: String?, timeZone: String?)] {
        guard enabled else { throw PublishModesError.unavailable }
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        let request = MKLocalSearch.Request(); request.naturalLanguageQuery = text
        if let region { request.region = region }
        let search = MKLocalSearch(request: request)
        let response = try await search.start(); try Task.checkCancellation()
        return response.mapItems.enumerated().compactMap { index, item in
            let coordinate = item.placemark.coordinate
            guard let place = try? PublishingPlace(id: "\(index):\(coordinate.latitude):\(coordinate.longitude)", name: item.name ?? "", address: item.placemark.title ?? item.name ?? "", latitude: coordinate.latitude, longitude: coordinate.longitude) else { return nil }
            return (place, item.placemark.isoCountryCode, item.timeZone?.identifier)
        }
    }
}
