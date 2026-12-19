import Foundation

/// Walk-to-record geometry (chengyin `docs/api/mini-template.md` §2, server `WalkTrackSimplifier`).
/// The phone keeps the track in memory only and uploads the simplified line: Douglas–Peucker at 8 m,
/// at most 500 points, so no raw high-frequency track leaves the device or is written to disk.
public struct WalkTrackPoint: Equatable, Sendable {
    public var lng: Double
    public var lat: Double
    public init(lng: Double, lat: Double) { self.lng = lng; self.lat = lat }

    /// Finite, in range and not the 0/0 "no fix" value (server `GeoCoordinates.parse`).
    public var isUsable: Bool {
        lng.isFinite && lat.isFinite && (-180...180).contains(lng) && (-90...90).contains(lat) && !(lng == 0 && lat == 0)
    }
}

public enum WalkTrackSimplifier {
    public static let toleranceMeters = 8.0
    public static let maximumPoints = 500
    /// `walk/save` accepts 2–20 000 points.
    public static let maximumSubmittedPoints = 20_000
    static let earthRadius = 6_371_008.8

    /// Unusable fixes and repeats dropped, then Douglas–Peucker; the tolerance doubles until the cap holds.
    public static func simplify(_ points: [WalkTrackPoint], tolerance: Double = toleranceMeters,
                                maximum: Int = maximumPoints) -> [WalkTrackPoint] {
        var clean: [WalkTrackPoint] = []
        clean.reserveCapacity(points.count)
        for point in points where point.isUsable && point != clean.last { clean.append(point) }
        guard clean.count > 2 else { return clean }
        var epsilon = max(tolerance, 0.01)
        var kept = douglasPeucker(clean, epsilon: epsilon)
        while kept.count > max(maximum, 2) {
            epsilon *= 2
            kept = douglasPeucker(clean, epsilon: epsilon)
        }
        return kept
    }

    /// Haversine length of the line in metres.
    public static func length(_ points: [WalkTrackPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    public static func distance(_ a: WalkTrackPoint, _ b: WalkTrackPoint) -> Double {
        let dLat = (b.lat - a.lat) * .pi / 180, dLng = (b.lng - a.lng) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a.lat * .pi / 180) * cos(b.lat * .pi / 180) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Iterative, on a local equirectangular projection (metres) around the first point.
    static func douglasPeucker(_ points: [WalkTrackPoint], epsilon: Double) -> [WalkTrackPoint] {
        let origin = points[0]
        let scale = cos(origin.lat * .pi / 180)
        let xy = points.map { (($0.lng - origin.lng) * .pi / 180 * earthRadius * scale, ($0.lat - origin.lat) * .pi / 180 * earthRadius) }
        var keep = [Bool](repeating: false, count: points.count)
        keep[0] = true; keep[points.count - 1] = true
        var stack = [(0, points.count - 1)]
        while let (first, last) = stack.popLast() {
            guard last > first + 1 else { continue }
            var farthest = first, worst = 0.0
            for index in (first + 1)..<last {
                let d = segmentDistance(xy[index], xy[first], xy[last])
                if d > worst { worst = d; farthest = index }
            }
            if worst > epsilon {
                keep[farthest] = true
                stack.append((first, farthest)); stack.append((farthest, last))
            }
        }
        return points.indices.compactMap { keep[$0] ? points[$0] : nil }
    }

    static func segmentDistance(_ p: (Double, Double), _ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let dx = b.0 - a.0, dy = b.1 - a.1
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return hypot(p.0 - a.0, p.1 - a.1) }
        let t = max(0, min(1, ((p.0 - a.0) * dx + (p.1 - a.1) * dy) / lengthSquared))
        return hypot(p.0 - (a.0 + t * dx), p.1 - (a.1 + t * dy))
    }
}

/// The in-memory track of one walk. Fixes worse than `maximumAccuracyMeters` or closer than
/// `minimumStepMeters` to the last kept fix are dropped as they arrive; nothing is persisted.
public struct WalkTrackRecorder: Sendable {
    public static let maximumAccuracyMeters = 50.0
    public static let minimumStepMeters = 3.0

    public private(set) var points: [WalkTrackPoint] = []
    public private(set) var startedAt: Date?
    public private(set) var lastFixAt: Date?

    public init() {}

    /// False when the fix was dropped.
    @discardableResult
    public mutating func append(_ point: WalkTrackPoint, accuracy: Double, at time: Date) -> Bool {
        guard point.isUsable, accuracy.isFinite, accuracy >= 0, accuracy <= Self.maximumAccuracyMeters else { return false }
        if let last = points.last, WalkTrackSimplifier.distance(last, point) < Self.minimumStepMeters { return false }
        if startedAt == nil { startedAt = time }
        lastFixAt = time
        points.append(point)
        if points.count > WalkTrackSimplifier.maximumSubmittedPoints * 2 {
            points = WalkTrackSimplifier.simplify(points, maximum: WalkTrackSimplifier.maximumSubmittedPoints)
        }
        return true
    }

    /// What `walk/save` gets: the simplified line (nil with fewer than 2 usable points).
    public func uploadPoints() -> [WalkTrackPoint]? {
        let line = WalkTrackSimplifier.simplify(points)
        return line.count >= 2 ? line : nil
    }

    public var durationSeconds: Int {
        guard let startedAt, let lastFixAt else { return 0 }
        return max(0, Int(lastFixAt.timeIntervalSince(startedAt).rounded()))
    }

    /// Discard the walk (cancel, consent revoked).
    public mutating func clear() { points = []; startedAt = nil; lastFixAt = nil }
}
