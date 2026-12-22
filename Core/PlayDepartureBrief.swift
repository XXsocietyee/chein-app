import Foundation

/// 出发前 (mini-program `play-look.js _introBrief` + `play-fly.js _briefExtra`, prototype `showBrief`).
/// A topic with a look opens on this brief instead of the plain cover card. Only readings the client
/// actually holds are shown; a missing one is left out, never guessed.
public struct PlayDepartureBrief: Equatable, Sendable {
    public enum Unit: String, Equatable, Sendable { case minutes, kilometres, stops, year }
    public struct Stat: Equatable, Sendable {
        public let value: String
        public let unit: Unit
    }
    /// Kicker time of day from the first chapter time (`times[0]`): 正午 / 黄昏 / 入夜, otherwise 午后.
    public enum When: String, Equatable, Sendable { case afternoon, noon, dusk, night }

    public let when: When
    public let city: String?
    public let stats: [Stat]
    /// First stop name with a leading ordinal (`1 · `, `2.`, `3、`) removed (`play-fly.js stripNo`).
    public let firstName: String
    /// Empty while the server hides the address (`addressHidden`).
    public let firstAddress: String
    /// 「这条线有 N 个视角：A · B。」 from `look.story.povs`.
    public let povs: [String]
    /// `look.story.guide`: the 「先听…说两句」 button; `open` is the line it shows.
    public let guide: String?
    public let guideLine: String?

    /// - Parameters:
    ///   - minutes / kilometres: `totalTime` (seconds) and `totalMileage` from `/api/play/nodes` (r17-L31 sends both,
    ///     only when positive). The kilometre reading is the server value, as `play-fly.js _routeKm` prefers it.
    public static func make(look: PlayThemeLookTokens?, nodes: [PlayNode], city: String? = nil,
                            totalTimeSeconds: Double? = nil, totalMileage: Double? = nil) -> PlayDepartureBrief? {
        guard let look else { return nil }
        var stats: [Stat] = []
        if let seconds = totalTimeSeconds, seconds > 0, seconds < 1e9 { stats.append(Stat(value: String(Int((seconds / 60).rounded())), unit: .minutes)) }
        if let km = totalMileage, km > 0, km < 1e6 { stats.append(Stat(value: format(km), unit: .kilometres)) }
        if !nodes.isEmpty { stats.append(Stat(value: String(nodes.count), unit: .stops)) }
        // `_briefExtra` drops the chapter count and appends the story year.
        if let year = look.story?.year { stats.append(Stat(value: String(year), unit: .year)) }
        let when: When
        switch look.times.first?.uppercased() {
        case "NOON": when = .noon
        case "DUSK": when = .dusk
        case "NIGHT": when = .night
        default: when = .afternoon
        }
        let first = nodes.first
        let city = city?.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlayDepartureBrief(
            when: when, city: city?.isEmpty == false ? city : nil, stats: stats,
            firstName: stripOrdinal(first?.name ?? ""),
            firstAddress: first?.addressHidden == true ? "" : (first?.address ?? ""),
            povs: look.story?.povs ?? [], guide: look.story?.guide, guideLine: look.story?.open)
    }

    /// `stripNo`: `^\s*\d+\s*[·.、]\s*`.
    public static func stripOrdinal(_ name: String) -> String {
        name.replacingOccurrences(of: #"^\s*\d+\s*[·.、]\s*"#, with: "", options: .regularExpression)
    }

    /// JS `String(number)` for a positive kilometre value: no trailing `.0`.
    public static func format(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }
}

extension PlayDepartureBrief {
    /// The live read: `PlayNodesResult` carries `totalTime` / `totalMileage` since r17-L31.
    public static func make(look: PlayThemeLookTokens?, result: PlayNodesResult, city: String? = nil) -> PlayDepartureBrief? {
        make(look: look, nodes: result.nodes, city: city, totalTimeSeconds: result.totalTimeSeconds, totalMileage: result.totalMileageKm)
    }
}

/// 开场路线飞越 layout (mini-program `route-fly.js layoutFromCoords`, prototype `vmCustomLayout`): z17 Web-Mercator
/// pixels, rounded corners and two Chaikin passes. The native fly-over draws the same smoothed path on MapKit,
/// and its length is the kilometre reading the route card shows.
public enum PlayRouteFlyLayout {
    public struct Point: Equatable, Sendable { public var x: Double; public var y: Double }
    public struct Layout: Equatable, Sendable {
        /// Smoothed path as coordinates (latitude, longitude), for the map polyline.
        public let coordinates: [(latitude: Double, longitude: Double)]
        public let kilometres: Double
        public static func == (l: Layout, r: Layout) -> Bool {
            l.kilometres == r.kilometres && l.coordinates.count == r.coordinates.count
                && zip(l.coordinates, r.coordinates).allSatisfy { $0.latitude == $1.latitude && $0.longitude == $1.longitude }
        }
    }
    static let zoom = 17.0

    /// Route-card kilometres (`play-fly.js _routeKm`, r17-L31 order): the server `totalMileage` first (the along-the-road
    /// length the detail page shows), then the length computed from the stops. Nil when neither is positive.
    public static func routeKilometres(server: Double?, layout: Layout?) -> Double? {
        if let server, server.isFinite, server > 0 { return server }
        if let km = layout?.kilometres, km > 0 { return km }
        return nil
    }
    /// Route-card minutes: `Math.round(totalTime / 60)`; nil without a positive `totalTime`.
    public static func routeMinutes(totalTimeSeconds: Double?) -> Int? {
        guard let seconds = totalTimeSeconds, seconds.isFinite, seconds > 0 else { return nil }
        let minutes = Int((seconds / 60).rounded())
        return minutes > 0 ? minutes : nil
    }

    /// Stops in route order as (longitude, latitude). Fewer than two finite points is no layout.
    public static func layout(_ coords: [(longitude: Double, latitude: Double)]) -> Layout? {
        let pts = coords.filter { $0.longitude.isFinite && $0.latitude.isFinite && abs($0.latitude) < 85 }
        guard pts.count >= 2 else { return nil }
        let raw = pts.map { mercator($0.longitude, $0.latitude) }
        let path = smooth(roundCorners(raw, 34))
        var length = 0.0
        for i in 1..<path.count { length += hypot(path[i].x - path[i - 1].x, path[i].y - path[i - 1].y) }
        let metresPerPixel = 156543.03 * cos(pts[0].latitude * .pi / 180) / pow(2, zoom)
        let km = (length * metresPerPixel / 1000 * 100).rounded() / 100
        return Layout(coordinates: path.map(inverse), kilometres: km)
    }

    static func mercator(_ lng: Double, _ lat: Double) -> Point {
        let n = 256 * pow(2, zoom), s = sin(lat * .pi / 180)
        return Point(x: (lng + 180) / 360 * n, y: (0.5 - log((1 + s) / (1 - s)) / (4 * .pi)) * n)
    }
    static func inverse(_ p: Point) -> (latitude: Double, longitude: Double) {
        let n = 256 * pow(2, zoom)
        let lng = p.x / n * 360 - 180
        let lat = atan(sinh(.pi * (1 - 2 * p.y / n))) * 180 / .pi
        return (lat, lng)
    }
    static func roundCorners(_ pts: [Point], _ radius: Double) -> [Point] {
        guard pts.count >= 3 else { return pts }
        var out = [pts[0]]
        for i in 1..<(pts.count - 1) {
            let a = pts[i - 1], b = pts[i], c = pts[i + 1]
            let d1 = hypot(b.x - a.x, b.y - a.y), d2 = hypot(c.x - b.x, c.y - b.y)
            let r = min(radius, d1 * 0.45, d2 * 0.45)
            if r < 2 { out.append(b); continue }
            let p1 = Point(x: b.x + (a.x - b.x) / d1 * r, y: b.y + (a.y - b.y) / d1 * r)
            let p2 = Point(x: b.x + (c.x - b.x) / d2 * r, y: b.y + (c.y - b.y) / d2 * r)
            for k in 0...6 {
                let t = Double(k) / 6, u = 1 - t
                out.append(Point(x: u * u * p1.x + 2 * u * t * b.x + t * t * p2.x, y: u * u * p1.y + 2 * u * t * b.y + t * t * p2.y))
            }
        }
        out.append(pts[pts.count - 1])
        return out
    }
    static func smooth(_ pts: [Point]) -> [Point] {
        var p = pts
        for _ in 0..<2 {
            var q = [p[0]]
            for i in 0..<(p.count - 1) {
                let a = p[i], b = p[i + 1]
                q.append(Point(x: a.x * 0.75 + b.x * 0.25, y: a.y * 0.75 + b.y * 0.25))
                q.append(Point(x: a.x * 0.25 + b.x * 0.75, y: a.y * 0.25 + b.y * 0.75))
            }
            q.append(p[p.count - 1])
            p = q
        }
        return p
    }
}
