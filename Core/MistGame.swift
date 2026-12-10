import Foundation

// 迷雾 Mist v2 (owner-approved prototype 2026-12-05, `design/prototypes/mist/src/mist.js` on chengyin
// `design/mist-monopoly-prototypes`; GDD §13a). The game is your route: a narrow band of fog clears along the path,
// named streets complete at 90 %, a path that closes on itself clears what it encloses, three riddles a day.
// Pure value code: no location, network, persistence or copy. The app feeds it GCJ-02 fixes and renders its events.

/// Every number from the prototype (`mist.js` constants, metres). Do not tune here without the owner.
public enum MistRules {
    /// `BAND_M`: the fog band cut along the path (clear core 0.5×, soft edge to 1.5×).
    public static let bandMeters = 20.0
    /// A fix closer than 3 m to the last point is jitter, not a step (`RoamLiveSessionController` uses the same floor).
    public static let minMoveMeters = 3.0
    /// `STEP_M`: the path is resampled every 6 m.
    public static let stepMeters = 6.0
    /// `WALK_R`: a street sample counts as walked within 15 m (street snap).
    public static let walkSnapMeters = 15.0
    /// `SEE_M`: a place shows itself within 45 m.
    public static let seeMeters = 45.0
    /// `CHECK_M`: check-in range (the existing server rule is the same 130 m).
    public static let checkInMeters = 130.0
    /// `PICK_M`: a find is picked up within 26 m.
    public static let pickMeters = 26.0
    /// `GLOW_M` / `MAX_GLOWS`: lights through the fog within 170 m, at most five.
    public static let glowMeters = 170.0
    public static let maxGlows = 5
    /// Standing still this long opens the pocket. The prototype's `STILL_S` is 3.5 s on simulated movement; the merged
    /// mini-program (`mist-v2.js` `STILL_MS`, GDD §6.3) uses 20 s on real GPS, where 3.5 s fires between two fixes.
    public static let stillSeconds = 20.0
    /// `FAST_MPS` (mini-program, GDD §10): faster than this (bike and up) the fog still clears, but nothing is picked
    /// up and the guide stays quiet.
    public static let fastMetersPerSecond = 7.0
    /// The fog band profile the mini-program measured from the prototype's stamps (`BAND_LAYERS`): fully clear to
    /// 23.07 m from the path, gone by 29.59 m.
    public static let bandClearMeters = 23.07
    public static let bandFadeMeters = 29.59
    /// `LOOP_MIN` / `LOOP_BACK`: a loop must enclose 2,800 m² and reach back at least 26 steps; closure within 14 m.
    public static let loopMinArea = 2800.0
    public static let loopBack = 26
    public static let loopCloseMeters = 14.0
    /// After a loop closes, the next one is looked for only `loopBack` steps later (mini-program review guard: walking
    /// back over this walk's path otherwise closes a new, slightly different loop on every step).
    public static let loopCooldownSteps = 26
    /// A street is complete at 90 % of its samples.
    public static let streetDoneShare = 0.9
    /// Streets are sampled about every 12 m; a street needs 9 samples to count.
    public static let sampleSpacing = 12.0
    public static let streetMinSamples = 9
    /// Spatial grid for samples (`GC`).
    public static let gridCell = 40.0
    /// The live current-street bar picks the nearest named street within 22 m.
    public static let currentStreetMeters = 22.0
    /// `nearestStreet`: a name within 70 m.
    public static let nearestStreetMeters = 70.0
    /// Pickups within 5 s chain into ×2, ×3.
    public static let comboWindow = 5.0
    /// 信: a signal appears after 520 m, 170–260 m away, and is picked within 24 m.
    public static let signalAfterMeters = 520.0
    public static let signalMinMeters = 170.0
    public static let signalMaxMeters = 260.0
    public static let signalPickMeters = 24.0
    /// Riddle 三: the end of a lane within 14 m; dead ends closer than 60 m to the data edge do not count.
    public static let deadEndMeters = 14.0
    public static let deadEndEdgeMeters = 60.0
    /// District tiers (`TIERS`): 初见 10, 熟客 35, 点亮 60, 通透 90. Tier index 2 (60 %) is 点亮.
    public static let tierPercents: [Double] = [10, 35, 60, 90]
    public static let litTier = 2
    /// The cat guide speaks at most six unprompted lines per walk.
    public static let guideCap = 6
    /// The coach moves on after 70 m.
    public static let coachWalkMeters = 70.0
    /// A GPS jump longer than this is not drawn as a straight walked line (the session controller resets at 120 m).
    public static let maxJoinMeters = 120.0
    /// Object finds per km² of street data (prototype: 60 on its ~3.8 km² map).
    public static let objectsPerSquareKilometre = 15.7
    public static let objectMinSpacing = 70.0
    public static let objectEdgeMeters = 40.0
    /// The prototype's seed (`rnd`), so a city's objects are the same for every walker.
    public static let seed: UInt32 = 20_261_205
    /// Streets from place addresses (mini-program `addPlaces` / `lineOf`): at most 40 points per street name, points
    /// further than 800 m from the median are dropped, and a street end with no other street within 30 m is a dead end.
    public static let placeStreetMaxPoints = 40
    public static let placeStreetOutlierMeters = 800.0
    public static let deadEndOpenMeters = 30.0
    /// Objects per district on streets from place addresses (`FINDS_PER_DISTRICT`, one per 10 samples at most).
    public static let findsPerDistrict = 16
    /// Replaying a stored path snaps 1 m wider (`REPLAY_SLACK_M`): stored points are simplified.
    public static let replaySlackMeters = 1.0
}

// MARK: - Geometry

public struct MistGeo: Codable, Equatable, Hashable, Sendable {
    public var lat: Double
    public var lng: Double
    public init(lat: Double, lng: Double) { self.lat = lat; self.lng = lng }
}

/// Planar metres, x east, y south (screen-like, as in the prototype).
public struct MistPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    public func distance(to other: MistPoint) -> Double { hypot(other.x - x, other.y - y) }
}

/// Local equirectangular projection around a fixed origin. Accurate to well under a metre across a few kilometres.
public struct MistPlane: Equatable, Sendable {
    public let origin: MistGeo
    private let kx: Double
    private let ky: Double
    public init(origin: MistGeo) {
        self.origin = origin
        kx = 111_320 * cos(origin.lat * .pi / 180)
        ky = 110_574
    }
    public func point(_ g: MistGeo) -> MistPoint {
        MistPoint(x: (g.lng - origin.lng) * kx, y: (origin.lat - g.lat) * ky)
    }
    public func geo(_ p: MistPoint) -> MistGeo {
        MistGeo(lat: origin.lat - p.y / ky, lng: origin.lng + (kx == 0 ? 0 : p.x / kx))
    }
}

public enum MistGeometry {
    /// Shoelace area, m².
    public static func area(_ poly: [MistPoint]) -> Double {
        guard poly.count > 2 else { return 0 }
        var a = 0.0
        var j = poly.count - 1
        for i in 0..<poly.count {
            a += poly[j].x * poly[i].y - poly[i].x * poly[j].y
            j = i
        }
        return abs(a) / 2
    }
    /// Even-odd ray test (`inPoly`).
    public static func contains(_ poly: [MistPoint], _ p: MistPoint) -> Bool {
        guard poly.count > 2 else { return false }
        var inside = false
        var j = poly.count - 1
        for i in 0..<poly.count {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }
    public static func centroid(_ poly: [MistPoint]) -> MistPoint {
        guard !poly.isEmpty else { return MistPoint(x: 0, y: 0) }
        let n = Double(poly.count)
        return MistPoint(x: poly.reduce(0) { $0 + $1.x } / n, y: poly.reduce(0) { $0 + $1.y } / n)
    }
    /// `lineOf`: a straight line through points (principal axis), clipped to their extent. Points further than
    /// `outlier` metres from the median point are dropped first; nil under two points.
    public static func fitLine(_ pts: [MistPoint], outlier: Double) -> (MistPoint, MistPoint)? {
        guard !pts.isEmpty else { return nil }
        let xs = pts.map(\.x).sorted(), ys = pts.map(\.y).sorted()
        let median = MistPoint(x: xs[xs.count >> 1], y: ys[ys.count >> 1])
        let p = pts.filter { $0.distance(to: median) <= outlier }
        guard p.count >= 2 else { return nil }
        let c = centroid(p)
        var sxx = 0.0, syy = 0.0, sxy = 0.0
        for q in p {
            let dx = q.x - c.x, dy = q.y - c.y
            sxx += dx * dx; syy += dy * dy; sxy += dx * dy
        }
        let angle = 0.5 * atan2(2 * sxy, sxx - syy)
        let ux = cos(angle), uy = sin(angle)
        var t0 = Double.greatestFiniteMagnitude, t1 = -Double.greatestFiniteMagnitude
        for q in p {
            let t = (q.x - c.x) * ux + (q.y - c.y) * uy
            t0 = min(t0, t); t1 = max(t1, t)
        }
        return (MistPoint(x: c.x + ux * t0, y: c.y + uy * t0), MistPoint(x: c.x + ux * t1, y: c.y + uy * t1))
    }
    /// Douglas–Peucker, both ends kept. Used to keep the stored path small.
    public static func simplify(_ points: [MistPoint], epsilon: Double) -> [MistPoint] {
        guard points.count > 2 else { return points }
        var keep = [Bool](repeating: false, count: points.count)
        keep[0] = true; keep[points.count - 1] = true
        var stack: [(Int, Int)] = [(0, points.count - 1)]
        while let (s, e) = stack.popLast() {
            guard e > s + 1 else { continue }
            let a = points[s], b = points[e]
            let dx = b.x - a.x, dy = b.y - a.y, len = max(hypot(dx, dy), 1e-9)
            var best = -1.0, bi = s
            for i in (s + 1)..<e {
                let p = points[i]
                let d = abs(dy * p.x - dx * p.y + b.x * a.y - b.y * a.x) / len
                if d > best { best = d; bi = i }
            }
            if best > epsilon { keep[bi] = true; stack.append((s, bi)); stack.append((bi, e)) }
        }
        return points.indices.filter { keep[$0] }.map { points[$0] }
    }
}

/// The prototype's LCG (`rnd`): `s = s * 1664525 + 1013904223`, divided by 2³².
public struct MistRandom: Sendable {
    private var state: UInt32
    public init(seed: UInt32 = MistRules.seed) { state = seed }
    public mutating func next() -> Double {
        state = state &* 1_664_525 &+ 1_013_904_223
        return Double(state) / 4_294_967_296
    }
}

// MARK: - Street data

/// A city's public streets and districts (GDD §13a "Street data"). Bundled per city as JSON; GCJ-02 like every other
/// roam coordinate. `ways` holds every walkable way, named or not; ways that share a name are one street.
/// `landmarks` is optional (riddle 二 looks for a library in it).
public struct MistStreetCatalog: Codable, Equatable, Sendable {
    public struct Way: Codable, Equatable, Sendable {
        public let name: String
        /// `[[lat, lng], …]`.
        public let points: [[Double]]
        public init(name: String, points: [[Double]]) { self.name = name; self.points = points }
    }
    public struct Place: Codable, Equatable, Sendable {
        public let name: String
        public let lat: Double
        public let lng: Double
        public init(name: String, lat: Double, lng: Double) { self.name = name; self.lat = lat; self.lng = lng }
    }
    public let version: Int
    public let city: String
    public let datum: String
    public let ways: [Way]
    public let districts: [Place]
    public let landmarks: [Place]?
    /// nil: a bundled, georeferenced catalog. `MistStreetCatalog.placesSource`: streets fitted to place addresses.
    public let source: String?
    public init(version: Int = 1, city: String, datum: String = "gcj02", ways: [Way], districts: [Place], landmarks: [Place]? = nil,
                source: String? = nil) {
        self.version = version; self.city = city; self.datum = datum; self.ways = ways; self.districts = districts; self.landmarks = landmarks
        self.source = source
    }
    /// Stable identity of this data: walked-sample indexes in the ledger are only valid for the same catalog.
    public var identity: String {
        let points = ways.reduce(0) { $0 + $1.points.count }
        let base = "\(city)#\(version)#\(ways.count)#\(points)#\(districts.count)"
        return source.map { "\($0)#\(base)" } ?? base
    }
    public static let placesSource = "places"
    public var isFromPlaces: Bool { source == MistStreetCatalog.placesSource }

    /// The mini-program's street data (`mist-v2.js` `addPlaces` → `rebuild`) for a city without a bundled catalog:
    /// places that share a street name in their address are one street, a straight line is fitted through them,
    /// and a street needs nine 12 m samples (≈108 m). Districts are geohash-6 cells named after their longest street.
    /// `streets`: street name → `[[lat, lng], …]` (the ledger's `placeStreets`).
    public static func fromPlaceStreets(_ streets: [String: [[Double]]], plane: MistPlane) -> MistStreetCatalog {
        var ways: [Way] = []
        var cellCounts: [String: [String: Int]] = [:]
        var cellCentres: [String: MistGeo] = [:]
        for name in streets.keys.sorted() {
            let pts = (streets[name] ?? []).filter { $0.count == 2 }.map { plane.point(MistGeo(lat: $0[0], lng: $0[1])) }
            guard let line = MistGeometry.fitLine(pts, outlier: MistRules.placeStreetOutlierMeters) else { continue }
            let length = line.0.distance(to: line.1)
            let n = max(1, Int((length / MistRules.sampleSpacing).rounded()))
            guard n >= MistRules.streetMinSamples else { continue }
            let a = plane.geo(line.0), b = plane.geo(line.1)
            ways.append(Way(name: name, points: [[a.lat, a.lng], [b.lat, b.lng]]))
            for k in 0..<n {
                let t = (Double(k) + 0.5) / Double(n)
                let g = plane.geo(MistPoint(x: line.0.x + (line.1.x - line.0.x) * t, y: line.0.y + (line.1.y - line.0.y) * t))
                let cell = MistGeohash.cell(g, length: 6)
                cellCounts[cell.hash, default: [:]][name, default: 0] += 1
                cellCentres[cell.hash] = cell.centre
            }
        }
        let districts = cellCounts.keys.sorted().compactMap { hash -> Place? in
            guard let centre = cellCentres[hash], let counts = cellCounts[hash] else { return nil }
            // The district is named after the street with the most samples in it (ties: the first name in order).
            let best = counts.keys.sorted().max { (counts[$0] ?? 0) < (counts[$1] ?? 0) } ?? ""
            return Place(name: best, lat: centre.lat, lng: centre.lng)
        }
        return MistStreetCatalog(city: "", ways: ways, districts: districts, landmarks: nil, source: placesSource)
    }
}

/// The street in a place's address or name (mini-program `streetNameOf`): 「上海市徐汇区湖南路 105 号」→「湖南路」,
/// 「武康路 100 弄」→「武康路」. Empty when there is none.
public enum MistStreetNames {
    private static func regex(_ pattern: String) -> NSRegularExpression? { try? NSRegularExpression(pattern: pattern) }
    private static let prefixes: [NSRegularExpression] = [
        #"^[^路街巷弄]{2,8}?(?:省|自治区)"#, #"^[^路街巷弄]{1,7}?市"#, #"^[^路街巷弄]{1,7}?(?:区|县)"#,
    ].compactMap { MistStreetNames.regex($0) }
    private static let streetPattern = MistStreetNames.regex(#"^([\u4e00-\u9fa5]{1,10}?(?:大道|大街|[东南西北中]?路|街|胡同|巷|弄))"#)
    private static let wholeNamePattern = MistStreetNames.regex(#"^[\u4e00-\u9fa5]{1,10}(?:大道|大街|路|街|胡同|巷|弄)$"#)

    public static func street(address: String?, name: String?) -> String {
        var s = (address ?? "").components(separatedBy: .whitespacesAndNewlines).joined()
        for re in prefixes {
            let range = NSRange(s.startIndex..., in: s)
            s = re.stringByReplacingMatches(in: s, options: [], range: range, withTemplate: "")
        }
        let range = NSRange(s.startIndex..., in: s)
        if let pattern = streetPattern, let m = pattern.firstMatch(in: s, options: [], range: range), m.numberOfRanges > 1,
           let r = Range(m.range(at: 1), in: s) {
            return String(s[r])
        }
        let n = (name ?? "").components(separatedBy: .whitespacesAndNewlines).joined()
        let nameRange = NSRange(n.startIndex..., in: n)
        if let pattern = wholeNamePattern, pattern.firstMatch(in: n, options: [], range: nameRange) != nil { return n }
        return ""
    }
}

/// Geohash cells (the mini-program's districts are geohash-6 cells).
public enum MistGeohash {
    private static let alphabet = Array("0123456789bcdefghjkmnpqrstuvwxyz")
    /// The cell holding `geo`, and its centre.
    public static func cell(_ geo: MistGeo, length: Int) -> (hash: String, centre: MistGeo) {
        var la0 = -90.0, la1 = 90.0, lo0 = -180.0, lo1 = 180.0
        var hash = "", bit = 0, ch = 0, even = true
        while hash.count < length {
            if even {
                let m = (lo0 + lo1) / 2
                if geo.lng >= m { ch = (ch << 1) | 1; lo0 = m } else { ch <<= 1; lo1 = m }
            } else {
                let m = (la0 + la1) / 2
                if geo.lat >= m { ch = (ch << 1) | 1; la0 = m } else { ch <<= 1; la1 = m }
            }
            even.toggle()
            bit += 1
            if bit == 5 { hash.append(alphabet[ch]); bit = 0; ch = 0 }
        }
        return (hash, MistGeo(lat: (la0 + la1) / 2, lng: (lo0 + lo1) / 2))
    }
    /// FNV-1a over UTF-16 code units (the mini-program's `hashStr`), for per-district seeds.
    public static func seed(_ text: String) -> UInt32 {
        var h: UInt32 = 2_166_136_261
        for unit in text.utf16 { h ^= UInt32(unit); h = h &* 16_777_619 }
        return h
    }
}

/// Province names for riddle 一 (「名字里藏着一个省」).
public enum MistProvinces {
    public static let names = ["黑龙江", "内蒙古", "河北", "山西", "辽宁", "吉林", "江苏", "浙江", "安徽", "福建", "江西", "山东", "河南",
                               "湖北", "湖南", "广东", "海南", "四川", "贵州", "云南", "陕西", "甘肃", "青海", "台湾", "广西", "西藏",
                               "宁夏", "新疆"]
    public static func province(in name: String) -> String? { names.first { name.contains($0) } }
}

/// Street samples, the street list, the district map, the road graph and the object finds, built once per catalog.
public struct MistWorld: Equatable, Sendable {
    public struct Sample: Equatable, Sendable {
        public let point: MistPoint
        /// Index into `streets`, or -1 for an unnamed way or a short street.
        public let street: Int
        public let district: Int
    }
    public struct Street: Equatable, Sendable {
        public let name: String
        public let samples: [Int]
    }
    public let plane: MistPlane
    public let catalogID: String
    public let city: String
    public let samples: [Sample]
    public let streets: [Street]
    public let districtNames: [String]
    public let districtCentres: [MistPoint]
    public let districtTotals: [Int]
    /// Graph vertices with at least one edge (signals spawn on them).
    public let roadPoints: [MistPoint]
    /// Degree-1 vertices away from the data edge (riddle 三).
    public let deadEnds: [MistPoint]
    public let objects: [MistFind]
    public let landmarks: [(name: String, point: MistPoint)]
    /// Streets fitted to place addresses (`MistStreetCatalog.isFromPlaces`), not a bundled catalog.
    public let isFromPlaces: Bool
    private let grid: [Int64: [Int]]

    public static func == (lhs: MistWorld, rhs: MistWorld) -> Bool { lhs.catalogID == rhs.catalogID && lhs.plane == rhs.plane }

    /// `origin`: a fixed plane origin (streets from places use the ledger's, so the plane never moves under a walk);
    /// nil centres the plane on the data.
    public init(catalog: MistStreetCatalog, origin: MistGeo? = nil) {
        let all = catalog.ways.flatMap { $0.points }.filter { $0.count == 2 }
        let lat = all.isEmpty ? 0 : (all.map { $0[0] }.min()! + all.map { $0[0] }.max()!) / 2
        let lng = all.isEmpty ? 0 : (all.map { $0[1] }.min()! + all.map { $0[1] }.max()!) / 2
        let plane = MistPlane(origin: origin ?? MistGeo(lat: lat, lng: lng))
        self.plane = plane
        isFromPlaces = catalog.isFromPlaces
        catalogID = catalog.identity
        city = catalog.city
        districtNames = catalog.districts.map(\.name)
        districtCentres = catalog.districts.map { plane.point(MistGeo(lat: $0.lat, lng: $0.lng)) }
        landmarks = (catalog.landmarks ?? []).map { (name: $0.name, point: plane.point(MistGeo(lat: $0.lat, lng: $0.lng))) }

        // Bounds of the data, for the edge rules.
        let pts = all.map { plane.point(MistGeo(lat: $0[0], lng: $0[1])) }
        let minX = pts.map(\.x).min() ?? 0, maxX = pts.map(\.x).max() ?? 0
        let minY = pts.map(\.y).min() ?? 0, maxY = pts.map(\.y).max() ?? 0

        // Samples every ~12 m along each segment, at segment-relative midpoints (`(k + .5) / n`).
        let centres = districtCentres
        func districtOf(_ p: MistPoint) -> Int {
            var best = 0, bd = Double.greatestFiniteMagnitude
            for (i, c) in centres.enumerated() {
                let d = (c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y)
                if d < bd { bd = d; best = i }
            }
            return best
        }
        var rawSamples: [(MistPoint, String, Int)] = []
        var byName: [String: [Int]] = [:]
        var nameOrder: [String] = []
        for way in catalog.ways {
            let line = way.points.filter { $0.count == 2 }.map { plane.point(MistGeo(lat: $0[0], lng: $0[1])) }
            guard line.count > 1 else { continue }
            for i in 0..<(line.count - 1) {
                let a = line[i], b = line[i + 1]
                let n = max(1, Int((a.distance(to: b) / MistRules.sampleSpacing).rounded()))
                for k in 0..<n {
                    let t = (Double(k) + 0.5) / Double(n)
                    let p = MistPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                    let id = rawSamples.count
                    rawSamples.append((p, way.name, centres.isEmpty ? 0 : districtOf(p)))
                    if !way.name.isEmpty {
                        if byName[way.name] == nil { byName[way.name] = []; nameOrder.append(way.name) }
                        byName[way.name]?.append(id)
                    }
                }
            }
        }
        // A street is all ways that share a name, with at least nine samples.
        var streets: [Street] = []
        var streetIndex: [String: Int] = [:]
        for name in nameOrder {
            guard let ids = byName[name], ids.count >= MistRules.streetMinSamples else { continue }
            streetIndex[name] = streets.count
            streets.append(Street(name: name, samples: ids))
        }
        self.streets = streets
        let sampleList = rawSamples.map { Sample(point: $0.0, street: $0.1.isEmpty ? -1 : (streetIndex[$0.1] ?? -1), district: $0.2) }
        samples = sampleList
        var totals = [Int](repeating: 0, count: max(1, centres.count))
        for s in sampleList where s.district < totals.count { totals[s.district] += 1 }
        districtTotals = centres.isEmpty ? [] : totals

        var grid: [Int64: [Int]] = [:]
        for (i, s) in sampleList.enumerated() { grid[MistWorld.key(s.point), default: []].append(i) }
        self.grid = grid

        // Road graph: ways share exact vertices where they meet (OSM nodes).
        var nodeID: [String: Int] = [:]
        var nodes: [MistPoint] = []
        var degree: [Int] = []
        for way in catalog.ways {
            var previous: Int?
            for raw in way.points where raw.count == 2 {
                let key = String(format: "%.7f,%.7f", raw[0], raw[1])
                let id: Int
                if let known = nodeID[key] { id = known } else {
                    id = nodes.count; nodeID[key] = id
                    nodes.append(plane.point(MistGeo(lat: raw[0], lng: raw[1]))); degree.append(0)
                }
                if let previous, previous != id { degree[previous] += 1; degree[id] += 1 }
                previous = id
            }
        }
        let roads = nodes.indices.filter { degree[$0] > 0 }.map { nodes[$0] }
        let edge = MistRules.deadEndEdgeMeters
        if catalog.isFromPlaces {
            // Fitted streets share no vertices: signals spawn on street samples, and a street end is a dead end when
            // no other street passes within 30 m of it (`rebuild` → DEADENDS).
            roadPoints = sampleList.map(\.point)
            var ends: [MistPoint] = []
            for street in streets {
                guard let first = street.samples.first, let last = street.samples.last else { continue }
                let way = catalog.ways.first { $0.name == street.name }
                let line = (way?.points ?? []).filter { $0.count == 2 }.map { plane.point(MistGeo(lat: $0[0], lng: $0[1])) }
                let endpoints = line.count >= 2 ? [line[0], line[line.count - 1]] : [sampleList[first].point, sampleList[last].point]
                let own = streetIndex[street.name] ?? -1
                for e in endpoints {
                    let gx = Int64(floor(e.x / MistRules.gridCell)), gy = Int64(floor(e.y / MistRules.gridCell))
                    var open = false
                    for ix in (gx - 1)...(gx + 1) {
                        for iy in (gy - 1)...(gy + 1) {
                            for id in grid[(ix << 32) ^ (iy & 0xFFFF_FFFF)] ?? [] where !open {
                                let s = sampleList[id]
                                if s.street != own, s.point.distance(to: e) <= MistRules.deadEndOpenMeters { open = true }
                            }
                        }
                    }
                    if !open { ends.append(e) }
                }
            }
            deadEnds = ends
        } else {
            roadPoints = roads
            deadEnds = nodes.indices.filter { degree[$0] == 1 }.map { nodes[$0] }
                .filter { $0.x > minX + edge && $0.y > minY + edge && $0.x < maxX - edge && $0.y < maxY - edge }
        }

        if catalog.isFromPlaces {
            self.objects = MistWorld.districtObjects(samples: sampleList, streets: streets, districts: catalog.districts, plane: plane)
            return
        }

        // Objects (`makeWorld`): seeded points on the road graph, 70 m apart, named after the nearest street.
        var objects: [MistFind] = []
        let area = max(0, (maxX - minX) * (maxY - minY)) / 1_000_000
        let target = min(400, max(10, Int((area * MistRules.objectsPerSquareKilometre).rounded())))
        var rnd = MistRandom()
        let kinds = MistObjectKind.allCases
        var n = 0, tries = 0
        let lookup = MistWorld.StreetLookup(samples: sampleList, streets: streets, grid: grid)
        while tries < target * 10, n < target, !roads.isEmpty {
            tries += 1
            let q = roads[min(roads.count - 1, Int(rnd.next() * Double(roads.count)))]
            let x = q.x + (rnd.next() - 0.5) * 14, y = q.y + (rnd.next() - 0.5) * 14
            let e = MistRules.objectEdgeMeters
            if x < minX + e || y < minY + e || x > maxX - e || y > maxY - e { continue }
            let p = MistPoint(x: x, y: y)
            if objects.contains(where: { plane.point($0.geo).distance(to: p) < MistRules.objectMinSpacing }) { continue }
            guard let street = lookup.nearestName(p, within: MistRules.nearestStreetMeters) else { continue }
            let kind = kinds[n % kinds.count]
            let number = kind == .doorplate ? 20 + Int(rnd.next() * 380) : nil
            objects.append(MistFind(id: "o\(n)", type: .object, kind: kind, street: street, number: number,
                                    lineIndex: (n >> 3) % 2, placeID: nil, placeName: nil, category: nil, geo: plane.geo(p)))
            n += 1
        }
        self.objects = objects
    }

    /// Objects on streets from places (`buildFinds`): per district (geohash-6 cell) with at least nine samples, seeded
    /// by the cell (`hashStr('mist:' + d)`), one per ten samples up to 16, 70 m apart. Ids are `o:<cell>:<n>`, so the
    /// engine can keep a district's objects once made.
    static func districtObjects(samples: [Sample], streets: [Street], districts: [MistStreetCatalog.Place], plane: MistPlane) -> [MistFind] {
        var byDistrict: [Int: [Int]] = [:]
        for (i, s) in samples.enumerated() where s.street >= 0 { byDistrict[s.district, default: []].append(i) }
        let kinds = MistObjectKind.allCases
        var out: [MistFind] = []
        for d in byDistrict.keys.sorted() {
            guard d < districts.count, let ids = byDistrict[d], ids.count >= MistRules.streetMinSamples else { continue }
            let key = MistGeohash.cell(MistGeo(lat: districts[d].lat, lng: districts[d].lng), length: 6).hash
            var rnd = MistRandom(seed: MistGeohash.seed("mist:" + key))
            let cap = min(MistRules.findsPerDistrict, Int(ceil(Double(ids.count) / 10)))
            var made: [MistPoint] = []
            var n = 0, tries = 0
            while tries < 600, n < cap {
                tries += 1
                let s = samples[ids[min(ids.count - 1, Int(rnd.next() * Double(ids.count)))]]
                let p = MistPoint(x: s.point.x + (rnd.next() - 0.5) * 14, y: s.point.y + (rnd.next() - 0.5) * 14)
                if made.contains(where: { $0.distance(to: p) < MistRules.objectMinSpacing }) { continue }
                let kind = kinds[n % kinds.count]
                let number = kind == .doorplate ? 20 + Int(rnd.next() * 380) : nil
                made.append(p)
                out.append(MistFind(id: "o:\(key):\(n)", type: .object, kind: kind, street: streets[s.street].name, number: number,
                                    lineIndex: (n >> 3) % 2, placeID: nil, placeName: nil, category: nil, geo: plane.geo(p)))
                n += 1
            }
        }
        return out
    }

    static func key(_ p: MistPoint) -> Int64 {
        let gx = Int64(floor(p.x / MistRules.gridCell)), gy = Int64(floor(p.y / MistRules.gridCell))
        return (gx << 32) ^ (gy & 0xFFFF_FFFF)
    }
    /// Sample ids in the 3×3 grid cells around `p`.
    public func nearbySamples(_ p: MistPoint) -> [Int] {
        let gx = Int64(floor(p.x / MistRules.gridCell)), gy = Int64(floor(p.y / MistRules.gridCell))
        var out: [Int] = []
        for ix in (gx - 1)...(gx + 1) { for iy in (gy - 1)...(gy + 1) { out += grid[(ix << 32) ^ (iy & 0xFFFF_FFFF)] ?? [] } }
        return out
    }
    public func district(of p: MistPoint) -> Int? {
        guard !districtCentres.isEmpty else { return nil }
        var best = 0, bd = Double.greatestFiniteMagnitude
        for (i, c) in districtCentres.enumerated() {
            let d = (c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y)
            if d < bd { bd = d; best = i }
        }
        return best
    }
    /// `nearestStreet`: the closest named street within `within` metres.
    public func nearestStreet(_ p: MistPoint, within: Double = MistRules.nearestStreetMeters) -> String? {
        StreetLookup(samples: samples, streets: streets, grid: grid).nearestName(p, within: within)
    }

    struct StreetLookup {
        let samples: [Sample]
        let streets: [Street]
        let grid: [Int64: [Int]]
        func nearestName(_ p: MistPoint, within: Double) -> String? {
            let r = Int64(ceil(within / MistRules.gridCell))
            let gx = Int64(floor(p.x / MistRules.gridCell)), gy = Int64(floor(p.y / MistRules.gridCell))
            var best: Int?, bd = within
            for ix in (gx - r)...(gx + r) {
                for iy in (gy - r)...(gy + r) {
                    for id in grid[(ix << 32) ^ (iy & 0xFFFF_FFFF)] ?? [] {
                        let s = samples[id]
                        guard s.street >= 0 else { continue }
                        let d = s.point.distance(to: p)
                        if d < bd { bd = d; best = s.street }
                    }
                }
            }
            return best.map { streets[$0].name }
        }
    }
}

// MARK: - Finds, riddles, events

/// The seven object kinds (`KIND`), in prototype order: 店猫, 门牌, 梧桐叶, 井盖, 邮筒, 老窗, 单车.
public enum MistObjectKind: String, Codable, CaseIterable, Sendable {
    case cat, doorplate, leaf, manhole, mailbox, window, bike
    /// `KIND[kind][0]`.
    public var hex: UInt32 {
        switch self {
        case .cat: return 0xFF9F0A
        case .doorplate: return 0x0A84FF
        case .leaf: return 0x30D158
        case .manhole: return 0x8E8E93
        case .mailbox: return 0x2E9E5B
        case .window: return 0xAC8E68
        case .bike: return 0x64D2FF
        }
    }
}

/// `t`: 物 object, 店 place (stamp after check-in), 信 signal letter, 路 street sign.
public enum MistFindType: String, Codable, Sendable { case object, place, letter, sign }

public struct MistFind: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let type: MistFindType
    public let kind: MistObjectKind?
    /// The street an object, sign or letter belongs to.
    public let street: String?
    /// 门牌 number.
    public let number: Int?
    /// Which of the kind's two lines (`KIND[kind][1 + (n >> 3) % 2]`).
    public let lineIndex: Int
    public let placeID: Int?
    public let placeName: String?
    /// Place category label (餐厅, 咖啡, …).
    public let category: String?
    public let geo: MistGeo
    public init(id: String, type: MistFindType, kind: MistObjectKind?, street: String?, number: Int?, lineIndex: Int,
                placeID: Int?, placeName: String?, category: String?, geo: MistGeo) {
        self.id = id; self.type = type; self.kind = kind; self.street = street; self.number = number
        self.lineIndex = lineIndex; self.placeID = placeID; self.placeName = placeName; self.category = category; self.geo = geo
    }
    /// The collection key (`keep`): type and name.
    public var keepKey: String {
        switch type {
        case .object: return "object:\(kind?.rawValue ?? ""):\(street ?? ""):\(number ?? 0)"
        case .place: return "place:\(placeID ?? 0)"
        case .letter: return "letter:\(street ?? "")"
        case .sign: return "sign:\(street ?? "")"
        }
    }
}

public enum MistRiddleKind: String, Codable, Sendable { case name, loop, dead }

public struct MistRiddle: Codable, Equatable, Sendable {
    public let kind: MistRiddleKind
    /// 一 / 二 / 三.
    public let index: Int
    /// riddle 一: the street (any street hiding a province solves it; then it is that street); riddle 二: the building.
    public var answer: String?
    /// riddle 一: the province hidden in the name (hint 「地图上找找「湖」字」 uses its first character).
    public var province: String?
    /// riddle 二: the building the loop must enclose.
    public let target: MistGeo?
    public var done: Bool
    public var hinted: Bool
}

/// The morning letter: three riddles, all open at once, for one local day.
public struct MistLetter: Codable, Equatable, Sendable {
    public let day: String
    public var riddles: [MistRiddle]
}

public struct MistStamp: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case riddle, district }
    public let kind: Kind
    /// riddle index (1…3) or district index.
    public let index: Int
    /// district tier for a district stamp.
    public let tier: Int?
    public let day: String
    /// The district's name when it was stamped (district indexes move when streets from places grow).
    public var name: String? = nil
}

public struct MistKept: Codable, Equatable, Sendable {
    public let find: MistFind
    public var count: Int
}

public struct MistLoop: Equatable, Sendable {
    public let polygon: [MistGeo]
    public let area: Double
    public let centre: MistGeo
    /// Radius of the bounding box, metres (the flood runs inward from it).
    public let radius: Double
    public let southWest: MistGeo
    public let northEast: MistGeo
}

/// What happened on a step. The app turns each into feedback, in this order (prototype order of feedback).
public enum MistEvent: Equatable, Sendable {
    case placeSeen(placeID: Int)
    case picked(MistFind, combo: Int)
    case streetDone(name: String, sign: MistFind)
    case loopClosed(MistLoop, uncovered: [MistFind])
    /// `delay`: the prototype lets the street or loop moment land first (1.9 s / 1.7 s).
    case riddleSolved(index: Int, kind: MistRiddleKind, delay: Double)
    case tierUp(district: Int, tier: Int)
    /// `direction` 0 东, 1 东南, 2 南, 3 西南, 4 西, 5 西北, 6 北, 7 东北.
    case signal(direction: Int, meters: Double)
    case coach(step: Int)
    case firstPick
}
