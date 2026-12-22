import Foundation
import CoreLocation
#if canImport(MapKit)
import MapKit
#endif
import CheinDesign

// 本局战报 · the walked route under the ruler (ui-1 run-report, design/ui1-1222 C1).
// Route source, in this order: the saved track → a walking route between the stops' coordinates → only the stops.
// No coordinates at all → no map (the page starts with the title and the three numbers).
// Times come from the memory timeline (本局回忆) moments; a stop without a moment shows only its number.

/// A coordinate that can be compared and stored (`CLLocationCoordinate2D` is neither Equatable nor Sendable).
struct JourneyReportPoint: Equatable, Sendable {
    var latitude: Double
    var longitude: Double

    init(_ latitude: Double, _ longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(coordinate.latitude, coordinate.longitude)
    }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

/// One stop of the run, as the report and the memory timeline send it. Absent values stay nil.
struct JourneyReportStop: Equatable, Identifiable {
    let id: String
    let name: CheinCopy
    var kind: CheinCopy? = nil
    var score: Int? = nil
    var point: JourneyReportPoint? = nil
    /// "14:26" from the 本局回忆 moment at this stop; nil shows only the stop number.
    var time: String? = nil
    /// The player's photo at this stop (asset path in previews, https in live data).
    var photo: String? = nil
}

/// Everything the top of the page needs. Live data fills it; nothing here is invented.
struct JourneyReportRoute: Equatable {
    var stops: [JourneyReportStop]
    /// The saved walking track, oldest first. Empty when the run kept none.
    var track: [JourneyReportPoint] = []
    /// The walked distance the server reports for this run; nil hides "· 1.61 公里".
    var walkedMeters: Double? = nil

    var located: [JourneyReportPoint] { stops.compactMap(\.point) }
    var hasMap: Bool { !located.isEmpty || track.count >= 2 }

    /// Fill each stop's time from the memory timeline (moment place name → time). Unmatched stops keep nil.
    func timed(by moments: [(place: String, time: String?)]) -> JourneyReportRoute {
        var byPlace: [String: String] = [:]
        for moment in moments {
            if let time = moment.time, !time.isEmpty, byPlace[moment.place] == nil { byPlace[moment.place] = time }
        }
        var copy = self
        copy.stops = stops.map { stop in
            var stop = stop
            stop.time = byPlace[stop.name.zh] ?? byPlace[stop.name.en]
            return stop
        }
        return copy
    }
}

enum JourneyReportRouteSource: Equatable {
    case track, walking, stopsOnly
}

/// A polyline with distances, and where along it each stop sits. Distances are metres on a local flat projection,
/// which is exact enough for a walk of a few kilometres.
struct JourneyReportPath: Equatable {
    let source: JourneyReportRouteSource
    let points: [JourneyReportPoint]
    let cumulative: [Double]
    /// Distance along `points` for each stop, never decreasing.
    let stopDistances: [Double]
    /// `points` as MapKit coordinates, converted once (the grey line is drawn from this every frame of a drag).
    let coordinates: [CLLocationCoordinate2D]

    static func == (lhs: JourneyReportPath, rhs: JourneyReportPath) -> Bool {
        lhs.source == rhs.source && lhs.points == rhs.points && lhs.stopDistances == rhs.stopDistances
    }

    var length: Double { cumulative.last ?? 0 }
    /// Draw a line only for a real route; stops-only moves the marker between the dots without a line.
    var drawsLine: Bool { source != .stopsOnly && points.count >= 2 }

    init(source: JourneyReportRouteSource, points: [JourneyReportPoint], stopPoints: [JourneyReportPoint?]) {
        self.source = source
        self.points = points
        self.coordinates = points.map(\.coordinate)
        let flat = Self.flatten(points)
        var cumulative: [Double] = [0]
        for index in flat.indices.dropFirst() {
            cumulative.append(cumulative[index - 1] + hypot(flat[index].x - flat[index - 1].x, flat[index].y - flat[index - 1].y))
        }
        self.cumulative = points.isEmpty ? [] : cumulative
        // Project each located stop onto the line, searching forward from the previous stop so a route that passes
        // the same corner twice keeps the stops in order. A stop without a coordinate stays where the last one was.
        var distances: [Double] = []
        var segment = 0
        var last = 0.0
        let origin = points.first ?? JourneyReportPoint(0, 0)
        for stop in stopPoints {
            guard let stop, flat.count >= 2 else {
                distances.append(last)
                continue
            }
            let p = Self.flat(stop, origin: origin)
            var best = (distance: Double.infinity, along: last, segment: segment)
            for index in segment..<(flat.count - 1) {
                let a = flat[index], b = flat[index + 1]
                let dx = b.x - a.x, dy = b.y - a.y
                let len2 = dx * dx + dy * dy
                let t = len2 > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2)) : 0
                let qx = a.x + dx * t, qy = a.y + dy * t
                let off = hypot(p.x - qx, p.y - qy)
                if off < best.distance - 0.5 {
                    best = (off, cumulative[index] + (cumulative[index + 1] - cumulative[index]) * t, index)
                }
            }
            last = max(last, best.along)
            segment = best.segment
            distances.append(last)
        }
        self.stopDistances = distances
    }

    /// The point at `distance` metres along the line (clamped to its ends).
    func point(at distance: Double) -> JourneyReportPoint? {
        guard let first = points.first else { return nil }
        guard points.count >= 2 else { return first }
        let d = max(0, min(length, distance))
        let index = segmentEnd(d)
        let span = cumulative[index] - cumulative[index - 1]
        let t = span > 0 ? (d - cumulative[index - 1]) / span : 0
        let a = points[index - 1], b = points[index]
        return JourneyReportPoint(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t)
    }

    /// The line from the start to `distance` metres: the walked part.
    func walked(to distance: Double) -> [JourneyReportPoint] {
        guard points.count >= 2, let end = point(at: distance) else { return [] }
        var out = Array(points[0..<segmentEnd(max(0, min(length, distance)))])
        out.append(end)
        return out
    }

    /// First index ≥ 1 whose cumulative distance reaches `d` (binary search; at most the last index).
    private func segmentEnd(_ d: Double) -> Int {
        var lo = 1, hi = cumulative.count - 1
        while lo < hi {
            let mid = (lo + hi) / 2
            if cumulative[mid] < d { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }

    /// Distance along the line for a fractional stop position (2.5 = halfway between the 3rd and 4th stop).
    func distance(atStop position: Double) -> Double {
        guard let lastIndex = stopDistances.indices.last else { return 0 }
        let v = max(0, min(Double(lastIndex), position))
        let i = min(max(0, lastIndex - 1), Int(v.rounded(.down)))
        guard lastIndex > 0 else { return stopDistances[0] }
        let f = v - Double(i)
        return stopDistances[i] + (stopDistances[i + 1] - stopDistances[i]) * f
    }

    // MARK: Building

    /// Route source in the brief's order. `walkingLegs` is one leg per pair of consecutive located stops, or nil
    /// when the directions are not (yet) there.
    static func build(_ route: JourneyReportRoute, walkingLegs: [[JourneyReportPoint]]? = nil) -> JourneyReportPath? {
        let stopPoints = route.stops.map(\.point)
        if route.track.count >= 2 {
            return JourneyReportPath(source: .track, points: route.track, stopPoints: stopPoints)
        }
        let located = route.located
        guard !located.isEmpty else { return nil }
        if let legs = walkingLegs, located.count >= 2, legs.count == located.count - 1, legs.allSatisfy({ $0.count >= 2 }) {
            var line: [JourneyReportPoint] = []
            for leg in legs { line.append(contentsOf: line.isEmpty ? leg : Array(leg.dropFirst())) }
            return JourneyReportPath(source: .walking, points: line, stopPoints: stopPoints)
        }
        return JourneyReportPath(source: .stopsOnly, points: located, stopPoints: stopPoints)
    }

    private struct Flat { let x: Double; let y: Double }

    private static func flat(_ p: JourneyReportPoint, origin: JourneyReportPoint) -> Flat {
        let k = cos(origin.latitude * .pi / 180)
        return Flat(x: (p.longitude - origin.longitude) * 111_320 * k, y: (p.latitude - origin.latitude) * 110_540)
    }

    private static func flatten(_ points: [JourneyReportPoint]) -> [Flat] {
        guard let origin = points.first else { return [] }
        return points.map { flat($0, origin: origin) }
    }
}

#if canImport(MapKit)
/// Walking directions between consecutive stops (`MKDirections`, `.walking`). Any failed leg → nil, and the page
/// falls back to the stops only. No location permission is needed: both ends are the stops' own coordinates.
enum JourneyReportWalking {
    @MainActor
    static func legs(between points: [JourneyReportPoint]) async -> [[JourneyReportPoint]]? {
        guard points.count >= 2 else { return nil }
        var legs: [[JourneyReportPoint]] = []
        for index in 0..<(points.count - 1) {
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: points[index].coordinate))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: points[index + 1].coordinate))
            request.transportType = .walking
            guard let response = try? await MKDirections(request: request).calculate(),
                  let polyline = response.routes.first?.polyline, polyline.pointCount >= 2 else { return nil }
            if Task.isCancelled { return nil }
            let raw = polyline.points()
            legs.append((0..<polyline.pointCount).map { JourneyReportPoint(raw[$0].coordinate) })
        }
        return legs
    }
}
#endif

#if DEBUG
/// Preview / CheinHost sample only (never in a release build): the 外滩夜行 run of `L05ReportData`, with stop
/// coordinates along the Bund, a short saved track and the memory timeline's times.
extension JourneyReportRoute {
    static func sample(stopCount: Int? = nil, track: Bool = true, coordinates: Bool = true, times: Bool = true) -> JourneyReportRoute {
        let points: [JourneyReportPoint] = [
            JourneyReportPoint(31.2290, 121.4995), JourneyReportPoint(31.2421, 121.4879), JourneyReportPoint(31.2398, 121.4886),
            JourneyReportPoint(31.2357, 121.4917), JourneyReportPoint(31.2322, 121.4942), JourneyReportPoint(31.2262, 121.4997)
        ]
        let nodes = L05ReportData.nodes.prefix(stopCount ?? L05ReportData.nodes.count)
        let stops = nodes.enumerated().map { index, node in
            JourneyReportStop(
                id: "s\(index)", name: node.name, kind: node.kind, score: node.score,
                point: coordinates ? points[index] : nil, photo: node.picture
            )
        }
        let trackPoints: [JourneyReportPoint] = [
            points[0], JourneyReportPoint(31.2331, 121.4972), JourneyReportPoint(31.2376, 121.4926), points[1],
            JourneyReportPoint(31.2410, 121.4880), points[2], JourneyReportPoint(31.2380, 121.4899), points[3],
            JourneyReportPoint(31.2340, 121.4930), points[4], JourneyReportPoint(31.2296, 121.4968), points[5]
        ]
        var route = JourneyReportRoute(
            stops: stops,
            track: track && coordinates ? trackPoints : [],
            walkedMeters: track && coordinates ? 3_200 : nil
        )
        if times {
            route = route.timed(by: L05Memories.beats.map { (place: $0.place.zh, time: $0.time) })
        }
        return route
    }
}
#endif
