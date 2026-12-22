import Foundation

/// c1-IMPROVE-4: MP `pages/play/utils/remaining-route.js` — straight-line distance from the last finished stop
/// (or the first stop) through the unfinished stops in order. Streets are longer, so the UI says "about".
/// The play snapshot carries no route duration, so the app shows distance only (MP adds minutes from `totalTime`).
public enum PlayRemainingRoute {
    public struct Stop: Equatable {
        public let latitude: Double?
        public let longitude: Double?
        public let done: Bool
        public init(latitude: Double?, longitude: Double?, done: Bool) {
            self.latitude = latitude; self.longitude = longitude; self.done = done
        }
    }

    /// Nil when nothing is left or the remaining path is under 50 m.
    public static func meters(_ stops: [Stop]) -> Double? {
        let left = stops.filter { !$0.done }
        guard !left.isEmpty else { return nil }
        let lastDone = stops.lastIndex { $0.done }
        let path = ((lastDone.map { [stops[$0]] } ?? []) + left).compactMap { stop -> (Double, Double)? in
            guard let lat = stop.latitude, let lng = stop.longitude, lat.isFinite, lng.isFinite, lat != 0 else { return nil }
            return (lat, lng)
        }
        guard path.count > 1 else { return nil }
        var total = 0.0
        for i in 1..<path.count { total += haversine(path[i - 1], path[i]) }
        return total >= 50 ? total : nil
    }

    public static func meters(in snapshot: PlaySnapshot) -> Double? {
        meters(snapshot.visibleNodes.map { Stop(latitude: $0.latitude, longitude: $0.longitude, done: snapshot.isDone($0)) })
    }

    private static func haversine(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let r = 6_371_000.0, rad = Double.pi / 180
        let dLat = (b.0 - a.0) * rad, dLng = (b.1 - a.1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a.0 * rad) * cos(b.0 * rad) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * r * asin(min(1, sqrt(h)))
    }
}
