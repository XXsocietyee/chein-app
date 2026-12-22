import Foundation

/// Who is signed in and whether location may be read, for every studio2 page.
/// The pages are built on separate branches: this file must stay byte-identical on all of them.
/// The app registers one instance at launch; without one the pages show their signed-out state.
@MainActor
public final class Studio2Account {
    /// The signed-in account (the `Studio2DraftStore` folder); nil when signed out.
    public let id: @MainActor () -> String?
    /// Whether the user agreement already allows reading the location. Never shows anything.
    public let locationAllowed: @MainActor () -> Bool
    /// Shows the agreement first when it is missing, then answers. Call it only from a tap.
    public let askForLocation: @MainActor () async -> Bool

    public init(
        id: @escaping @MainActor () -> String?,
        locationAllowed: @escaping @MainActor () -> Bool = { false },
        askForLocation: @escaping @MainActor () async -> Bool = { false }
    ) {
        self.id = id
        self.locationAllowed = locationAllowed
        self.askForLocation = askForLocation
    }
}

extension Studio2Place {
    /// Straight-line (great-circle) metres between two points in the same coordinate system: for "have I arrived" and "how far is the next stop".
    public static func metres(latitude lat1: Double, longitude lon1: Double, toLatitude lat2: Double, longitude lon2: Double) -> Double {
        let rad = Double.pi / 180
        let dLat = (lat2 - lat1) * rad
        let dLon = (lon2 - lon1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * rad) * cos(lat2 * rad) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * 6_371_000 * asin(min(1, sqrt(h)))
    }

    public func metres(to other: Studio2Place) -> Double {
        Self.metres(latitude: latitude, longitude: longitude, toLatitude: other.latitude, longitude: other.longitude)
    }

    /// One leg of a walk along a street grid: north-south plus east-west. A straight line would promise too short a walk.
    public func walkMetres(to other: Studio2Place) -> Double {
        let corner = (latitude: other.latitude, longitude: longitude)
        return Self.metres(latitude: latitude, longitude: longitude, toLatitude: corner.latitude, longitude: corner.longitude)
            + Self.metres(latitude: corner.latitude, longitude: corner.longitude, toLatitude: other.latitude, longitude: other.longitude)
    }

    /// The length of a walk through the places in this order, as "步行约". The only route length in studio2.
    public static func routeMetres(_ places: [Studio2Place]) -> Double {
        zip(places, places.dropFirst()).reduce(0) { $0 + $1.0.walkMetres(to: $1.1) }
    }
}
