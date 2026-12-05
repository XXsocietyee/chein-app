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
    /// `STILL_S`: standing still this long opens the pocket.
    public static let stillSeconds = 3.5
    /// `LOOP_MIN` / `LOOP_BACK`: a loop must enclose 2,800 m² and reach back at least 26 steps; closure within 14 m.
    public static let loopMinArea = 2800.0
    public static let loopBack = 26
    public static let loopCloseMeters = 14.0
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
    public init(version: Int = 1, city: String, datum: String = "gcj02", ways: [Way], districts: [Place], landmarks: [Place]? = nil) {
        self.version = version; self.city = city; self.datum = datum; self.ways = ways; self.districts = districts; self.landmarks = landmarks
    }
    /// Stable identity of this data: walked-sample indexes in the ledger are only valid for the same catalog.
    public var identity: String {
        let points = ways.reduce(0) { $0 + $1.points.count }
        return "\(city)#\(version)#\(ways.count)#\(points)#\(districts.count)"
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
    private let grid: [Int64: [Int]]

    public static func == (lhs: MistWorld, rhs: MistWorld) -> Bool { lhs.catalogID == rhs.catalogID && lhs.plane == rhs.plane }

    public init(catalog: MistStreetCatalog) {
        let all = catalog.ways.flatMap { $0.points }.filter { $0.count == 2 }
        let lat = all.isEmpty ? 0 : (all.map { $0[0] }.min()! + all.map { $0[0] }.max()!) / 2
        let lng = all.isEmpty ? 0 : (all.map { $0[1] }.min()! + all.map { $0[1] }.max()!) / 2
        let plane = MistPlane(origin: MistGeo(lat: lat, lng: lng))
        self.plane = plane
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
        roadPoints = roads
        let edge = MistRules.deadEndEdgeMeters
        deadEnds = nodes.indices.filter { degree[$0] == 1 }.map { nodes[$0] }
            .filter { $0.x > minX + edge && $0.y > minY + edge && $0.x < maxX - edge && $0.y < maxY - edge }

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
    /// riddle 一: the street; riddle 二: the building.
    public let answer: String?
    /// riddle 一: the province hidden in the name (hint 「地图上找找「湖」字」 uses its first character).
    public let province: String?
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
