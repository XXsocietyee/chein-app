import Foundation

/// What a device keeps between walks (local only; server sync stays off, `PersonalFogFeature.revealSyncEnabled`).
/// Paths and loops are stored as coordinates so the cleared map persists without street data too.
public struct MistLedger: Codable, Equatable, Sendable {
    public var version = 1
    /// `MistStreetCatalog.identity` the walked samples belong to.
    public var catalogID: String?
    /// Every walk's path, simplified (fog never comes back).
    public var bands: [[MistGeo]] = []
    /// Every closed loop.
    public var loops: [[MistGeo]] = []
    public var walkedSamples: [Int] = []
    public var doneFinds: [String] = []
    public var spotFinds: [String] = []
    public var seenPlaces: [Int] = []
    public var kept: [MistKept] = []
    public var stamps: [MistStamp] = []
    public var tierSeen: [Int] = []
    public var letter: MistLetter?
    public var coachDone = false
    /// Geohash-7 cells of past walks (the same cells `/api/roam/reveal` received). Kept for the cell fog and a future sync.
    public var tiles: [String] = []
    public var walks: Int = 0
    public init() {}

    /// Stored path points are capped; the oldest walks are thinned further rather than dropped.
    public static let maxBandPoints = 60_000
}

/// A finished walk, for the settlement. No time or distance (owner ruling).
public struct MistWalkResult: Equatable, Sendable {
    public let finds: [MistFind]
    public let streets: [String]
    public let loops: [[MistGeo]]
    /// City share of walked street before and after, percent. nil without street data.
    public let percentBefore: Double?
    public let percentAfter: Double?
    public let solved: Int
    public let track: [MistGeo]
    /// Nearest street names at the start and the end; nil falls back to 家门口 / 这一带.
    public let fromStreet: String?
    public let toStreet: String?
    public let cats: Int
}

/// One walk's moving state.
public struct MistWalkState: Equatable, Sendable {
    public var track: [MistPoint] = []
    public var trackGeo: [MistGeo] = []
    /// Index in `track` where loop search starts (a GPS gap restarts it).
    public var loopFrom = 0
    /// Index in `trackGeo` where each drawn segment starts (GPS gaps break the line).
    public var segmentStarts: [Int] = [0]
    public var distance = 0.0
    public var finds: [MistFind] = []
    public var streets: [String] = []
    public var loops: [MistLoop] = []
    public var percentBefore: Double?
    public var signal: MistPoint?
    public var signalDone = false
    public var combo = 0
    public var comboAt: Double = -1_000
    public var lastMoveAt: Double = 0
    public var guideLines = 0
    public var coachStep: Int?
}

/// The game. Feed it fixes; read its state; turn its events into feedback.
public struct MistEngine: Equatable, Sendable {
    public let world: MistWorld?
    public let plane: MistPlane
    public private(set) var ledger: MistLedger
    public private(set) var walk: MistWalkState?
    /// This walk's pocket: picked, not yet looked at.
    public private(set) var pocket: [MistFind] = []
    /// Places from the server read (店).
    public private(set) var places: [MistFind] = []
    public private(set) var currentStreet: String?
    public private(set) var me: MistPoint?
    public private(set) var heading = 0.0

    private var walked: [Bool]
    private var streetWalked: [Int]
    private var districtWalked: [Int]
    private var walkedCount = 0
    private var done: Set<String>
    private var spot: Set<String>
    private var seen: Set<Int>

    /// `world` nil: no street data for this city. Paths, loops, places and pocket still work; streets, districts,
    /// objects, signals and riddles 一 / 三 do not, and the city share is unknown (shown as an em dash).
    public init(world: MistWorld?, ledger: MistLedger, fallbackOrigin: MistGeo? = nil) {
        self.world = world
        plane = world?.plane ?? MistPlane(origin: fallbackOrigin ?? ledger.bands.first?.first ?? MistGeo(lat: 0, lng: 0))
        var stored = ledger
        let count = world?.samples.count ?? 0
        walked = [Bool](repeating: false, count: count)
        streetWalked = [Int](repeating: 0, count: world?.streets.count ?? 0)
        districtWalked = [Int](repeating: 0, count: world?.districtTotals.count ?? 0)
        if let world {
            if stored.catalogID != world.catalogID {
                stored.catalogID = world.catalogID; stored.walkedSamples = []; stored.tierSeen = []
            }
            if stored.tierSeen.count != world.districtNames.count { stored.tierSeen = [Int](repeating: -1, count: world.districtNames.count) }
        }
        done = Set(stored.doneFinds); spot = Set(stored.spotFinds); seen = Set(stored.seenPlaces)
        self.ledger = stored
        if let world {
            for id in stored.walkedSamples where id >= 0 && id < count && !walked[id] {
                walked[id] = true; walkedCount += 1
                let s = world.samples[id]
                if s.street >= 0 { streetWalked[s.street] += 1 }
                if s.district < districtWalked.count { districtWalked[s.district] += 1 }
            }
        }
    }

    // MARK: Readings

    public var hasStreetData: Bool { world != nil && !(world?.samples.isEmpty ?? true) }
    /// `cityPct`: walked share of all street samples. nil without street data (an em dash, never 0).
    public var cityPercent: Double? {
        guard let world, !world.samples.isEmpty else { return nil }
        return Double(walkedCount) / Double(world.samples.count) * 100
    }
    public func districtPercent(_ i: Int) -> Double? {
        guard let world, i < world.districtTotals.count else { return nil }
        return Double(districtWalked[i]) / Double(max(1, world.districtTotals[i])) * 100
    }
    public static func tier(of percent: Double) -> Int {
        var t = -1
        for (i, v) in MistRules.tierPercents.enumerated() where percent >= v { t = i }
        return t
    }
    /// `stPct`: the street's progress toward 90 %, as 0…100.
    public func streetPercent(_ name: String) -> Int? {
        guard let world, let i = world.streets.firstIndex(where: { $0.name == name }) else { return nil }
        return min(100, Int((Double(streetWalked[i]) / Double(world.streets[i].samples.count) / MistRules.streetDoneShare * 100).rounded()))
    }
    public func streetIsDone(_ name: String) -> Bool {
        guard let world, let i = world.streets.firstIndex(where: { $0.name == name }) else { return false }
        return isDone(street: i, world: world)
    }
    public var completedStreets: [String] {
        guard let world else { return [] }
        return world.streets.indices.filter { isDone(street: $0, world: world) }.map { world.streets[$0].name }
    }
    public var loopCount: Int { ledger.loops.count }
    public var riddles: [MistRiddle] { ledger.letter?.riddles ?? [] }
    public var solvedRiddles: Int { riddles.filter(\.done).count }
    public func isSeen(placeID: Int) -> Bool { seen.contains(placeID) }
    public func isDone(_ find: MistFind) -> Bool { done.contains(find.id) }
    public func isSpot(_ find: MistFind) -> Bool { spot.contains(find.id) }
    /// Top three districts by share (passport home).
    public var topDistricts: [(index: Int, percent: Double)] {
        guard let world else { return [] }
        return world.districtNames.indices.compactMap { i in districtPercent(i).map { (i, $0) } }
            .sorted { $0.1 > $1.1 }.prefix(3).map { (index: $0.0, percent: $0.1) }
    }
    public var allFinds: [MistFind] { (world?.objects ?? []) + places }
    /// Finds still in the fog (`open`): not picked, and a place only until it has been seen.
    public var openFinds: [MistFind] {
        allFinds.filter { !done.contains($0.id) && !($0.type == .place && seen.contains($0.placeID ?? -1)) }
    }
    /// Lights through the fog: open, not uncovered by a loop, within 170 m, nearest five. `closeness` 0…1.
    public func glows() -> [(find: MistFind, closeness: Double)] {
        guard let me else { return [] }
        return openFinds.filter { !spot.contains($0.id) }
            .map { ($0, plane.point($0.geo).distance(to: me)) }
            .filter { $0.1 < MistRules.glowMeters }
            .sorted { $0.1 < $1.1 }
            .prefix(MistRules.maxGlows)
            .map { (find: $0.0, closeness: 1 - $0.1 / MistRules.glowMeters) }
    }
    /// Finds a loop has uncovered: shown as stickers until picked.
    public var spotFinds: [MistFind] { openFinds.filter { spot.contains($0.id) } }
    /// Where the signal is, for the arrow around the player.
    public var signalGeo: MistGeo? {
        guard let walk, let s = walk.signal, !walk.signalDone else { return nil }
        return plane.geo(s)
    }
    /// Sample points of completed streets (they glow softly under everything).
    public var completedStreetSamples: [MistGeo] {
        guard let world else { return [] }
        return world.streets.indices.filter { isDone(street: $0, world: world) }
            .flatMap { world.streets[$0].samples.map { world.plane.geo(world.samples[$0].point) } }
    }
    public func streetSamples(_ name: String) -> [MistGeo] {
        guard let world, let street = world.streets.first(where: { $0.name == name }) else { return [] }
        return street.samples.map { world.plane.geo(world.samples[$0].point) }
    }
    public func nearestPlace(within meters: Double) -> MistFind? {
        guard let me else { return nil }
        return places.filter { seen.contains($0.placeID ?? -1) }
            .map { ($0, plane.point($0.geo).distance(to: me)) }
            .filter { $0.1 <= meters }.min { $0.1 < $1.1 }?.0
    }

    // MARK: Letter

    /// The morning letter for `day`; a new day writes a new one. Needs street data for riddles 一 and 三.
    public mutating func prepareLetter(day: String, near: MistGeo?) {
        if ledger.letter?.day == day { return }
        guard let world else { ledger.letter = nil; return }
        let centre = near.map(plane.point) ?? MistPoint(x: 0, y: 0)
        var riddles: [MistRiddle] = []
        // 一: a street whose name hides a province, nearest first; the day rotates among them.
        let named = world.streets.filter { MistProvinces.province(in: $0.name) != nil }
            .sorted { distance(of: $0, to: centre, world: world) < distance(of: $1, to: centre, world: world) }
        if !named.isEmpty {
            let pick = named[min(named.count - 1, MistEngine.dayIndex(day) % min(3, named.count))]
            riddles.append(MistRiddle(kind: .name, index: 1, answer: pick.name, province: MistProvinces.province(in: pick.name),
                                      target: nil, done: false, hinted: false))
        }
        // 二: a loop around the library nearest to you (藏书最多的那栋楼).
        if let lib = world.landmarks.filter({ $0.name.contains("图书馆") }).min(by: { $0.point.distance(to: centre) < $1.point.distance(to: centre) }) {
            riddles.append(MistRiddle(kind: .loop, index: 2, answer: lib.name, province: nil, target: plane.geo(lib.point), done: false, hinted: false))
        }
        // 三: any lane with no way out.
        if !world.deadEnds.isEmpty {
            riddles.append(MistRiddle(kind: .dead, index: 3, answer: nil, province: nil, target: nil, done: false, hinted: false))
        }
        ledger.letter = riddles.isEmpty ? nil : MistLetter(day: day, riddles: riddles)
    }
    public mutating func hint(_ index: Int) {
        guard var letter = ledger.letter, let i = letter.riddles.firstIndex(where: { $0.index == index }) else { return }
        letter.riddles[i].hinted = true
        ledger.letter = letter
    }
    static func dayIndex(_ day: String) -> Int { day.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF } }
    private func distance(of street: MistWorld.Street, to p: MistPoint, world: MistWorld) -> Double {
        street.samples.map { world.samples[$0].point.distance(to: p) }.min() ?? .greatestFiniteMagnitude
    }

    // MARK: Places

    /// Server places as 店 finds. Keeps the order of the read.
    public mutating func setPlaces(_ values: [(id: Int, name: String, category: String, geo: MistGeo)]) {
        places = values.map { MistFind(id: "p\($0.id)", type: .place, kind: nil, street: nil, number: nil, lineIndex: 0,
                                       placeID: $0.id, placeName: $0.name, category: $0.category, geo: $0.geo) }
    }

    /// A confirmed check-in stamps the place into the pocket (`checkin`).
    public mutating func checkedIn(placeID: Int) -> MistFind? {
        guard walk != nil, let place = places.first(where: { $0.placeID == placeID }) else { return nil }
        let stamp = MistFind(id: "st\(place.id)", type: .place, kind: nil, street: nil, number: nil, lineIndex: 0,
                             placeID: placeID, placeName: place.placeName, category: place.category, geo: place.geo)
        guard !pocket.contains(where: { $0.id == stamp.id }), !(walk?.finds.contains(where: { $0.id == stamp.id }) ?? false) else { return nil }
        pocket.append(stamp); walk?.finds.append(stamp)
        return stamp
    }

    // MARK: Walking

    public mutating func startWalk(at now: Double, coach: Bool) -> [MistEvent] {
        var state = MistWalkState()
        state.percentBefore = cityPercent
        state.lastMoveAt = now
        state.coachStep = coach && !ledger.coachDone ? 0 : nil
        walk = state
        pocket = []
        return state.coachStep == nil ? [] : [.coach(step: 0)]
    }

    /// One accepted fix. Interpolates every 6 m from the last point, marks streets, looks for loops, then picks.
    public mutating func move(to geo: MistGeo, at now: Double) -> [MistEvent] {
        guard walk != nil else { return [] }
        let p = plane.point(geo)
        var events: [MistEvent] = []
        guard let last = walk?.track.last else {
            walk?.track = [p]; walk?.trackGeo = [geo]; walk?.lastMoveAt = now
            me = p
            events += afterMove(at: now)
            return events
        }
        let d = last.distance(to: p)
        // GPS jitter while standing still is not a step (same 3 m floor as the session controller).
        guard d >= MistRules.minMoveMeters else { return [] }
        heading = atan2(p.y - last.y, p.x - last.x)
        if d > MistRules.maxJoinMeters {
            // A gap: start a new line here; loops never close across it.
            walk?.track.append(p); walk?.trackGeo.append(geo)
            walk?.loopFrom = (walk?.track.count ?? 1) - 1
            walk?.segmentStarts.append((walk?.trackGeo.count ?? 1) - 1)
            walk?.lastMoveAt = now
            me = p
            events += afterMove(at: now)
            return events
        }
        walk?.distance += d
        walk?.lastMoveAt = now
        let n = max(1, Int(ceil(d / MistRules.stepMeters)))
        for k in 1...n {
            let t = Double(k) / Double(n)
            let q = MistPoint(x: last.x + (p.x - last.x) * t, y: last.y + (p.y - last.y) * t)
            walk?.track.append(q); walk?.trackGeo.append(plane.geo(q))
            for street in markWalk(q) { events += streetDone(street) }
            if let loopEvents = checkLoop() { events += loopEvents }
        }
        me = p
        events += progress()
        events += afterMove(at: now)
        return events
    }

    /// Pocket opens itself after 3.5 s standing still (`STILL_S`), once per stop.
    public func shouldOpenPocket(at now: Double, lastOpenedAt: Double?) -> Bool {
        guard let walk, !pocket.isEmpty, walk.coachStep == nil else { return false }
        let still = now - walk.lastMoveAt
        guard still > MistRules.stillSeconds else { return false }
        if let lastOpenedAt, lastOpenedAt >= walk.lastMoveAt { return false }
        return true
    }

    /// The cat guide's budget (`say`): unprompted lines stop after six per walk.
    public mutating func spendGuideLine(priority: Int) -> Bool {
        guard walk != nil else { return false }
        if priority > 0 { walk?.guideLines += 1; return true }
        guard (walk?.guideLines ?? 0) < MistRules.guideCap else { return false }
        walk?.guideLines += 1
        return true
    }

    /// `revNext` finished: the pocket goes into the collection.
    public mutating func keepPocket() {
        for f in pocket { keep(f) }
        pocket = []
    }

    public mutating func solveForDebug(_ index: Int) -> [MistEvent] { solve(index: index, delay: 0) }

    /// `endWalk`: keep what is left in the pocket, store the path, and hand back the settlement.
    public mutating func endWalk() -> MistWalkResult? {
        guard let state = walk else { return nil }
        keepPocket()
        let simplified = simplifiedSegments(state)
        for segment in simplified where segment.count > 1 { ledger.bands.append(segment) }
        thinBandsIfNeeded()
        ledger.walks += 1
        ledger.walkedSamples = walked.indices.filter { walked[$0] }
        let from = state.track.first.flatMap { world?.nearestStreet($0) }
        let to = state.track.last.flatMap { world?.nearestStreet($0) }
        let cats = state.finds.filter { $0.kind == .cat }.count
        let result = MistWalkResult(finds: state.finds, streets: state.streets, loops: state.loops.map(\.polygon),
                                    percentBefore: state.percentBefore, percentAfter: cityPercent,
                                    solved: solvedRiddles, track: state.trackGeo, fromStreet: from, toStreet: to, cats: cats)
        walk = nil
        currentStreet = nil
        return result
    }

    /// The ledger to save now, with this walk's path so far included (a crash keeps what was walked).
    public var ledgerSnapshot: MistLedger {
        var copy = ledger
        copy.walkedSamples = walked.indices.filter { walked[$0] }
        if let walk { for segment in simplifiedSegments(walk) where segment.count > 1 { copy.bands.append(segment) } }
        return copy
    }

    public mutating func recordTiles(_ tiles: [String]) {
        guard !tiles.isEmpty else { return }
        var set = Set(ledger.tiles)
        let before = set.count
        set.formUnion(tiles)
        if set.count != before { ledger.tiles = set.sorted() }
    }

    // MARK: Internals

    private func isDone(street i: Int, world: MistWorld) -> Bool {
        Double(streetWalked[i]) / Double(world.streets[i].samples.count) >= MistRules.streetDoneShare
    }

    /// `markWalk`: samples within 15 m become walked; returns streets that just reached 90 %.
    private mutating func markWalk(_ p: MistPoint) -> [Int] {
        guard let world else { return [] }
        var completed: [Int] = []
        for id in world.nearbySamples(p) {
            guard !walked[id] else { continue }
            let s = world.samples[id]
            guard s.point.distance(to: p) <= MistRules.walkSnapMeters else { continue }
            walked[id] = true; walkedCount += 1
            if s.district < districtWalked.count { districtWalked[s.district] += 1 }
            if s.street >= 0 {
                let wasDone = isDone(street: s.street, world: world)
                streetWalked[s.street] += 1
                if !wasDone, isDone(street: s.street, world: world) { completed.append(s.street) }
            }
        }
        return completed
    }

    private mutating func streetDone(_ i: Int) -> [MistEvent] {
        guard let world, let me = walk?.track.last else { return [] }
        let name = world.streets[i].name
        let sign = MistFind(id: "st:\(name)", type: .sign, kind: nil, street: name, number: nil, lineIndex: 0,
                            placeID: nil, placeName: nil, category: nil, geo: plane.geo(me))
        walk?.streets.append(name)
        pocket.append(sign); walk?.finds.append(sign)
        var events: [MistEvent] = [.streetDone(name: name, sign: sign)]
        if let r = riddles.first(where: { $0.kind == .name && !$0.done && $0.answer == name }) {
            events += solve(index: r.index, delay: 1.9)
        }
        return events
    }

    /// `checkLoop`: the newest point lands within 14 m of an older one (at least 26 steps back) and the path between
    /// them encloses 2,800 m²; a loop much like one already closed this walk is skipped.
    private mutating func checkLoop() -> [MistEvent]? {
        guard let state = walk else { return nil }
        let t = state.track, n = t.count - 1
        guard n - state.loopFrom >= MistRules.loopBack + 6 else { return nil }
        let p = t[n]
        var tries = 0
        var i = n - MistRules.loopBack
        while i >= state.loopFrom && tries < 8 {
            let q = t[i]
            if abs(q.x - p.x) > MistRules.loopCloseMeters || abs(q.y - p.y) > MistRules.loopCloseMeters || q.distance(to: p) > MistRules.loopCloseMeters {
                i -= 1; continue
            }
            tries += 1
            let poly = Array(t[i...n])
            let area = MistGeometry.area(poly)
            if area < MistRules.loopMinArea { i -= 11; continue } // doubled back along a street: look further back
            let duplicate = state.loops.contains { l in
                abs(l.area - area) < l.area * 0.3 && MistGeometry.contains(poly, plane.point(l.centre))
            }
            if duplicate { i -= 11; continue }
            return closeLoop(poly, area: area)
        }
        return nil
    }

    private mutating func closeLoop(_ poly: [MistPoint], area: Double) -> [MistEvent] {
        let c = MistGeometry.centroid(poly)
        let xs = poly.map(\.x), ys = poly.map(\.y)
        let x0 = xs.min() ?? c.x, x1 = xs.max() ?? c.x, y0 = ys.min() ?? c.y, y1 = ys.max() ?? c.y
        let geoPoly = poly.map(plane.geo)
        let loop = MistLoop(polygon: geoPoly, area: area, centre: plane.geo(c), radius: hypot(x1 - x0, y1 - y0) / 2,
                            southWest: plane.geo(MistPoint(x: x0, y: y1)), northEast: plane.geo(MistPoint(x: x1, y: y0)))
        walk?.loops.append(loop)
        ledger.loops.append(geoPoly)
        let inside = allFinds.filter { !done.contains($0.id) && !spot.contains($0.id) && MistGeometry.contains(poly, plane.point($0.geo)) }
        for f in inside {
            spot.insert(f.id)
            if f.type == .place, let id = f.placeID { seen.insert(id) }
        }
        ledger.spotFinds = spot.sorted(); ledger.seenPlaces = seen.sorted()
        var events: [MistEvent] = [.loopClosed(loop, uncovered: inside)]
        if let r = riddles.first(where: { $0.kind == .loop && !$0.done }), let target = r.target,
           MistGeometry.contains(poly, plane.point(target)) {
            events += solve(index: r.index, delay: 1.7)
        } else if let r = riddles.first(where: { $0.kind == .loop && !$0.done }), r.target == nil,
                  places.contains(where: { ($0.placeName ?? "").contains("图书馆") && MistGeometry.contains(poly, plane.point($0.geo)) }) {
            events += solve(index: r.index, delay: 1.7)
        }
        if walk?.coachStep == 2 { events += coach(3) }
        return events
    }

    private mutating func solve(index: Int, delay: Double) -> [MistEvent] {
        guard var letter = ledger.letter, let i = letter.riddles.firstIndex(where: { $0.index == index }), !letter.riddles[i].done else { return [] }
        letter.riddles[i].done = true
        ledger.letter = letter
        ledger.stamps.append(MistStamp(kind: .riddle, index: index, tier: nil, day: letter.day))
        return [.riddleSolved(index: index, kind: letter.riddles[i].kind, delay: delay)]
    }

    /// `onProgress`: a district crossing a tier.
    private mutating func progress() -> [MistEvent] {
        var events: [MistEvent] = []
        if let world, let me, let d = world.district(of: me), let pct = districtPercent(d) {
            let t = MistEngine.tier(of: pct)
            if d < ledger.tierSeen.count, t > ledger.tierSeen[d] {
                ledger.tierSeen[d] = t
                if t >= 1 { ledger.stamps.append(MistStamp(kind: .district, index: d, tier: t, day: ledger.letter?.day ?? "")) }
                events.append(.tierUp(district: d, tier: t))
            }
        }
        if walk?.coachStep == 0, (walk?.distance ?? 0) > MistRules.coachWalkMeters { events += coach(1) }
        return events
    }

    /// `onMove`: places show themselves, finds are picked, the signal, riddle 三, the current street.
    private mutating func afterMove(at now: Double) -> [MistEvent] {
        guard let me else { return [] }
        var events: [MistEvent] = []
        for f in allFinds where !done.contains(f.id) {
            let d = plane.point(f.geo).distance(to: me)
            if f.type == .place {
                if let id = f.placeID, !seen.contains(id), d <= MistRules.seeMeters {
                    seen.insert(id); ledger.seenPlaces = seen.sorted()
                    events.append(.placeSeen(placeID: id))
                }
                continue
            }
            if d <= MistRules.pickMeters { events += pick(f, at: now) }
        }
        if let s = walk?.signal, walk?.signalDone == false, s.distance(to: me) < MistRules.signalPickMeters {
            walk?.signalDone = true
            let street = world?.nearestStreet(me)
            let letter = MistFind(id: "s\(ledger.walks)", type: .letter, kind: nil, street: street, number: nil, lineIndex: 0,
                                  placeID: nil, placeName: nil, category: nil, geo: plane.geo(me))
            events += pick(letter, at: now)
        }
        if walk?.signal == nil, walk?.signalDone == false, (walk?.distance ?? 0) > MistRules.signalAfterMeters, walk?.coachStep == nil {
            events += spawnSignal()
        }
        if let world, let r = riddles.first(where: { $0.kind == .dead && !$0.done }),
           world.deadEnds.contains(where: { abs($0.x - me.x) < MistRules.deadEndMeters && $0.distance(to: me) < MistRules.deadEndMeters }) {
            events += solve(index: r.index, delay: 0)
        }
        if let world {
            var best: String?, bd = MistRules.currentStreetMeters
            for id in world.nearbySamples(me) {
                let s = world.samples[id]
                guard s.street >= 0 else { continue }
                let d = s.point.distance(to: me)
                if d < bd { bd = d; best = world.streets[s.street].name }
            }
            currentStreet = best
        }
        return events
    }

    private mutating func pick(_ f: MistFind, at now: Double) -> [MistEvent] {
        guard !done.contains(f.id) else { return [] }
        done.insert(f.id); spot.remove(f.id)
        ledger.doneFinds = done.sorted(); ledger.spotFinds = spot.sorted()
        pocket.append(f); walk?.finds.append(f)
        let combo = now - (walk?.comboAt ?? -1_000) < MistRules.comboWindow ? (walk?.combo ?? 0) + 1 : 1
        walk?.combo = combo; walk?.comboAt = now
        var events: [MistEvent] = [.picked(f, combo: combo)]
        if walk?.coachStep == 1 { events += coach(2) }
        else if walk?.coachStep == nil, walk?.finds.filter({ $0.type != .sign && $0.type != .place }).count == 1 { events.append(.firstPick) }
        return events
    }

    private mutating func spawnSignal() -> [MistEvent] {
        guard let world, let me else { return [] }
        let candidates = world.roadPoints.filter {
            let d = $0.distance(to: me)
            return d > MistRules.signalMinMeters && d < MistRules.signalMaxMeters
        }
        guard !candidates.isEmpty else { return [] }
        var rnd = MistRandom(seed: MistRules.seed &+ UInt32(truncatingIfNeeded: ledger.walks &* 7_919))
        let q = candidates[min(candidates.count - 1, Int(rnd.next() * Double(candidates.count)))]
        walk?.signal = q
        // Screen-like y (south positive): 0° east, 90° south.
        let angle = atan2(q.y - me.y, q.x - me.x) * 180 / .pi
        let direction = Int(((angle + 360).truncatingRemainder(dividingBy: 360) / 45).rounded()) % 8
        return [.signal(direction: direction, meters: q.distance(to: me))]
    }

    private mutating func coach(_ step: Int) -> [MistEvent] {
        if step >= 3 {
            walk?.coachStep = nil
            ledger.coachDone = true
        } else {
            walk?.coachStep = step
        }
        return [.coach(step: step)]
    }

    private mutating func keep(_ f: MistFind) {
        if let i = ledger.kept.firstIndex(where: { $0.find.keepKey == f.keepKey }) { ledger.kept[i].count += 1 }
        else { ledger.kept.append(MistKept(find: f, count: 1)) }
    }

    private func simplifiedSegments(_ state: MistWalkState) -> [[MistGeo]] {
        let starts = state.segmentStarts + [state.trackGeo.count]
        var out: [[MistGeo]] = []
        for k in 0..<(starts.count - 1) where starts[k] < starts[k + 1] {
            let slice = state.trackGeo[starts[k]..<starts[k + 1]].map(plane.point)
            out.append(MistGeometry.simplify(Array(slice), epsilon: 3).map(plane.geo))
        }
        return out
    }

    /// Over the cap, the oldest half is simplified harder (10 m). Fog never comes back, so nothing is dropped.
    private mutating func thinBandsIfNeeded() {
        var total = ledger.bands.reduce(0) { $0 + $1.count }
        guard total > MistLedger.maxBandPoints else { return }
        for i in 0..<(ledger.bands.count / 2) {
            let before = ledger.bands[i].count
            ledger.bands[i] = MistGeometry.simplify(ledger.bands[i].map(plane.point), epsilon: 10).map(plane.geo)
            total -= before - ledger.bands[i].count
            if total <= MistLedger.maxBandPoints { break }
        }
    }
}
