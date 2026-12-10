import SwiftUI
import MapKit
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

extension NativeR2Flags {
    /// 迷雾 Mist v2 on the live roam screen (narrow fog, streets, loops, riddles, pocket). Default off;
    /// `-nativeR2.mistV2 YES` (or a stored `true`) turns it on. Off: the roam screen is unchanged.
    static var mistV2: Bool { isEnabled("nativeR2.mistV2", default: false) }
}

/// The city's street data (`MistStreets.json` in the app bundle, schema `MistStreetCatalog`, built offline by
/// `tools/mist_streets_from_overpass.py`). Missing data is not an error: the game runs without streets.
@MainActor enum MistCatalogSource {
    private static var loaded = false
    private static var cached: MistWorld?
    static func world() -> MistWorld? {
        if loaded { return cached }
        loaded = true
        guard let url = Bundle.main.url(forResource: "MistStreets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(MistStreetCatalog.self, from: data),
              !catalog.ways.isEmpty else { return nil }
        cached = MistWorld(catalog: catalog)
        return cached
    }
}

/// Device-local ledger per account scope (Application Support/mist). Server sync stays off.
@MainActor enum MistLedgerStore {
    static func fileURL(scopeKey: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        // FNV-1a over the scope key: one file per account and deployment, no account id in the file name.
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in scopeKey.utf8 { hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3 }
        return base.appendingPathComponent("mist", isDirectory: true).appendingPathComponent("ledger-\(String(hash, radix: 16)).json")
    }
    static func read(scopeKey: String) -> MistLedger {
        guard let url = fileURL(scopeKey: scopeKey), let data = try? Data(contentsOf: url),
              let ledger = try? JSONDecoder().decode(MistLedger.self, from: data) else { return MistLedger() }
        return ledger
    }
    static func write(_ ledger: MistLedger, scopeKey: String) {
        guard let url = fileURL(scopeKey: scopeKey), let data = try? JSONEncoder().encode(ledger) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// One top prompt (`say`): one at a time, by priority. `coach` prompts stay until the next step.
struct MistPrompt: Identifiable, Equatable {
    enum Icon: Equatable { case cat, sticker(glyph: String, color: CYRGB) }
    let id = UUID()
    let icon: Icon
    let title: String
    let sub: String?
    let priority: Int
    var coach: String? = nil
    var hold: Double = CYMist.Time.prompt
    var isGuide: Bool { icon == .cat }
}

/// The stamp that springs onto the screen (`slam`): a finished street, a solved riddle, a lit district.
struct MistStampMoment: Identifiable, Equatable {
    let id = UUID()
    let glyph: String
    let color: CYRGB
    let title: String
    let sub: String?
}

/// A picked find on its way from its spot on the map into the pocket counter.
struct MistFlight: Identifiable, Equatable {
    let id = UUID()
    let find: MistFind
}

/// Map drawing that plays out over time (kept: owner decision 2026-12-05).
enum MistMapEffect: Equatable {
    case sweep(samples: [MistGeo], origin: MistGeo)
    case flood(MistLoop)
    case ring(MistGeo, color: CYRGB)
    case label(MistGeo, text: String)
}
struct MistTimedEffect: Identifiable, Equatable {
    let id = UUID()
    let effect: MistMapEffect
    let start: Date
    let duration: Double
}

/// The camera pull-back after a loop.
struct MistCameraFocus: Equatable {
    let id = UUID()
    let southWest: MistGeo
    let northEast: MistGeo
}

/// The pocket reveal, one find at a time.
struct MistReveal: Equatable {
    var index: Int
    var flipped: Bool
}

@MainActor final class MistSessionModel: ObservableObject {
    @Published private(set) var engine: MistEngine?
    @Published private(set) var prompt: MistPrompt?
    @Published private(set) var stamp: MistStampMoment?
    @Published private(set) var flights: [MistFlight] = []
    @Published private(set) var effects: [MistTimedEffect] = []
    /// When each loop-uncovered find pops into view.
    @Published private(set) var uncoverTimes: [String: Date] = [:]
    @Published private(set) var cameraFocus: MistCameraFocus?
    @Published var reveal: MistReveal?
    @Published private(set) var pocketBump = 0
    @Published private(set) var combo: Int?
    @Published private(set) var result: MistWalkResult?
    @Published private(set) var fogRevision = 0
    @Published var riddlesShown = false
    @Published var atlasShown = false

    private var queue: [MistPrompt] = []
    private var promptUntil: Date?
    private var scopeKey: String?
    private var lastSave = Date.distantPast
    private var lastPocketOpen: Double?
    private var seenCheckins: Set<String> = []
    private var pendingRiddles: [Task<Void, Never>] = []
    /// The last server places, re-applied when the engine is rebuilt (a new scope or the first known position).
    private var lastPlaces: [RoamPlace] = []
    var locale = Locale.current
    /// Centre of the pocket counter in global space; a picked find flies there.
    var pocketTarget: CGPoint = .zero
    /// The screen's `@QuestifyReduceMotion` value: flights are skipped and the counter just changes.
    var reduceMotion = false

    var hasWalk: Bool { engine?.walk != nil }

    // MARK: Lifecycle

    /// Loads this account's ledger and the city's street data. Safe to call again; a new scope reloads.
    func configure(scopeKey: String?, origin: MistGeo?) {
        // Never swap the engine under a walk.
        if engine?.walk != nil { return }
        // Without street data the plane is centred on the first known position.
        let needsOrigin = engine?.world == nil && (engine?.plane.origin.lat ?? 0) == 0 && origin != nil
        if engine != nil, scopeKey == self.scopeKey, !needsOrigin { return }
        self.scopeKey = scopeKey
        let ledger = scopeKey.map(MistLedgerStore.read) ?? MistLedger()
        engine = MistEngine(world: MistCatalogSource.world(), ledger: ledger, fallbackOrigin: origin)
        engine?.prepareLetter(day: Self.today(), near: origin)
        fogRevision &+= 1
        if !lastPlaces.isEmpty { setPlaces(lastPlaces) }
    }

    static func today(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func startWalk(origin: MistGeo?) {
        if engine == nil || (engine?.world == nil && engine?.plane.origin.lat == 0) { configure(scopeKey: scopeKey, origin: origin) }
        guard var engine, engine.walk == nil else { return }
        engine.prepareLetter(day: Self.today(), near: origin)
        let coach = !engine.ledger.coachDone
        let events = engine.startWalk(at: Self.now(), coach: coach)
        self.engine = engine
        result = nil
        queue = []; prompt = nil
        seenCheckins = []
        if events.isEmpty {
            say(MistPrompt(icon: .cat, title: text("mist.cat.start"), sub: text("mist.cat.start.sub"), priority: 0, hold: CYMist.Time.promptLong))
        }
        handle(events)
    }

    func move(to coordinate: RoamCoordinate) {
        guard var engine, engine.walk != nil else { return }
        let events = engine.move(to: MistGeo(lat: coordinate.latitude, lng: coordinate.longitude), at: Self.now())
        self.engine = engine
        fogRevision &+= 1
        handle(events)
        if Date().timeIntervalSince(lastSave) > 60 { save() }
    }

    func setPlaces(_ places: [RoamPlace]) {
        lastPlaces = places
        guard var engine else { return }
        engine.setPlaces(places.compactMap { place -> (id: Int, name: String, category: String, geo: MistGeo)? in
            guard let point = place.coordinate else { return nil }
            return (id: place.id, name: place.name, category: Self.category(of: place), geo: MistGeo(lat: point.latitude, lng: point.longitude))
        })
        // Without a bundled street catalog, the street names in place addresses grow the street data (mini-program
        // `addPlaces`): streets, 全城的街 %, districts, objects and riddles 一 / 三 work in any city.
        let streetsChanged = engine.addPlaceStreets(places.compactMap { place -> (name: String, address: String?, geo: MistGeo)? in
            guard let point = place.coordinate else { return nil }
            return (name: place.name, address: place.address, geo: MistGeo(lat: point.latitude, lng: point.longitude))
        })
        engine.prepareLetter(day: Self.today(), near: nil)
        self.engine = engine
        if streetsChanged {
            fogRevision &+= 1
            save()
        }
    }

    /// A pause: the next fix starts a new line (nothing between is walked).
    func breakPath() {
        guard var engine, engine.walk != nil else { return }
        engine.breakPath()
        self.engine = engine
    }

    /// A confirmed check-in (`shop:1:<id>` or a discovered POI) stamps that place into the pocket.
    func syncCheckins(shopKeys: [String], poiIDs: [Int]) {
        let keys = Set(shopKeys.filter { $0.hasPrefix("shop:1:") } + poiIDs.map { "poi:\($0)" })
        let fresh = keys.subtracting(seenCheckins)
        seenCheckins.formUnion(keys)
        guard var engine, engine.walk != nil else { return }
        for key in fresh.sorted() {
            guard let id = Int(key.split(separator: ":").last ?? ""), let stamp = engine.checkedIn(placeID: id) else { continue }
            if reduceMotion { pocketBump &+= 1 } else { flights.append(MistFlight(find: stamp)) }
            say(MistPrompt(icon: .sticker(glyph: stamp.glyphAsset, color: CYMist.color(of: stamp)),
                           title: text("mist.checkin.title \(stamp.placeName ?? "")"), sub: text("mist.checkin.sub"), priority: 1))
        }
        self.engine = engine
    }

    /// The walk settled: keep the pocket, store the path, hand the settlement to the finish report.
    func finishWalk() {
        guard var engine, engine.walk != nil else { return }
        result = engine.endWalk()
        self.engine = engine
        for task in pendingRiddles { task.cancel() }
        pendingRiddles = []
        queue = []; prompt = nil; stamp = nil; reveal = nil
        fogRevision &+= 1
        save()
    }

    func save() {
        guard let scopeKey, let engine else { return }
        MistLedgerStore.write(engine.ledgerSnapshot, scopeKey: scopeKey)
        lastSave = Date()
    }

    func recordTiles(_ tiles: [String]) {
        guard var engine else { return }
        engine.recordTiles(tiles)
        self.engine = engine
    }

    /// Once a second while walking: prompt hold times and the pocket that opens itself when you stop.
    func tick(blocked: Bool) {
        let now = Date()
        if let until = promptUntil, now > until { nextPrompt() }
        guard !blocked, reveal == nil, let engine else { return }
        if engine.shouldOpenPocket(at: Self.now(), lastOpenedAt: lastPocketOpen) {
            lastPocketOpen = Self.now()
            openPocket()
        }
    }

    // MARK: Pocket

    func openPocket() {
        guard let engine else { return }
        if engine.pocket.isEmpty {
            say(MistPrompt(icon: .cat, title: text("mist.cat.pocketEmpty"), sub: text("mist.cat.pocketEmpty.sub"), priority: 1))
            return
        }
        lastPocketOpen = Self.now()
        reveal = MistReveal(index: 0, flipped: false)
    }
    func flipReveal() { reveal?.flipped.toggle() }
    func nextReveal() {
        guard let engine, let current = reveal else { return }
        if current.index + 1 < engine.pocket.count {
            reveal = MistReveal(index: current.index + 1, flipped: false)
        } else {
            keepPocket()
        }
    }
    func keepPocket() {
        guard var engine else { reveal = nil; return }
        engine.keepPocket()
        self.engine = engine
        reveal = nil
        save()
    }

    func hint(_ index: Int) {
        guard var engine else { return }
        engine.hint(index)
        self.engine = engine
        save()
    }

    func flightLanded(_ id: UUID) {
        flights.removeAll { $0.id == id }
        pocketBump &+= 1
    }

    func dismissStamp() { stamp = nil }

    // MARK: Events → feedback (prototype order)

    private func handle(_ events: [MistEvent]) {
        guard !events.isEmpty, let engine else { return }
        let now = Date()
        for event in events {
            switch event {
            case .placeSeen:
                break // the place pin shows itself on the map
            case let .picked(find, count):
                CYHaptics.impactLight.play()
                if reduceMotion { pocketBump &+= 1 } else { flights.append(MistFlight(find: find)) }
                effects.append(MistTimedEffect(effect: .ring(find.geo, color: CYMist.color(of: find)), start: now, duration: CYMist.Time.ring))
                combo = count > 1 ? count : nil
            case .firstPick:
                say(MistPrompt(icon: .cat, title: text("mist.cat.firstPick"), sub: text("mist.cat.firstPick.sub"), priority: 0))
            case let .streetDone(name, sign):
                CYHaptics.success.play()
                effects.append(MistTimedEffect(effect: .sweep(samples: engine.streetSamples(name), origin: sign.geo), start: now, duration: CYMist.Time.sweep))
                stamp = MistStampMoment(glyph: "mist_glyph_sign", color: CYMist.sign, title: text("mist.slam.street \(name)"), sub: text("mist.slam.street.sub"))
                pocketBump &+= 1
            case let .loopClosed(loop, uncovered):
                CYHaptics.impactLight.play()
                effects.append(MistTimedEffect(effect: .flood(loop), start: now, duration: CYMist.Time.flood))
                let hectares = String(format: "%.1f", loop.area / 10_000)
                effects.append(MistTimedEffect(effect: .label(loop.centre, text: text("mist.loop.hectares \(hectares)")), start: now, duration: CYMist.Time.label))
                for (i, find) in uncovered.enumerated() {
                    uncoverTimes[find.id] = now.addingTimeInterval(CYMist.Time.uncoverFirst + Double(i) * CYMist.Time.uncoverStep)
                }
                cameraFocus = MistCameraFocus(southWest: loop.southWest, northEast: loop.northEast)
                say(MistPrompt(icon: .sticker(glyph: "mist_glyph_loop", color: CYMist.paper), title: text("mist.loop.title"),
                               sub: uncovered.isEmpty ? text("mist.loop.clear") : text("mist.loop.found \(uncovered.count)"), priority: 2))
            case let .riddleSolved(index, kind, delay):
                let riddle = engine.riddles.first { $0.index == index }
                let task = Task { [weak self] in
                    if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
                    guard let self, !Task.isCancelled else { return }
                    self.solvedMoment(kind: kind, riddle: riddle)
                }
                pendingRiddles.append(task)
            case let .tierUp(district, tier):
                let name = engine.world.flatMap { district < $0.districtNames.count ? $0.districtNames[district] : nil } ?? ""
                let tierName = text(Self.tierKey(tier))
                let sub: String
                switch tier {
                case 2: sub = text("mist.tier.lit.sub")
                case 1: sub = text("mist.tier.stamp")
                default: sub = text("mist.tier.walked \(Int((engine.districtPercent(district) ?? 0).rounded()))")
                }
                say(MistPrompt(icon: .sticker(glyph: "mist_glyph_shop", color: CYMist.paper), title: text("mist.tier.title \(name) \(tierName)"),
                               sub: sub, priority: 2))
                if tier >= MistRules.litTier {
                    CYHaptics.success.play()
                    stamp = MistStampMoment(glyph: "mist_glyph_shop", color: CYMist.paper, title: text("mist.slam.lit \(name)"), sub: text("mist.slam.lit.sub"))
                }
            case let .signal(direction, meters):
                say(MistPrompt(icon: .cat, title: text("mist.signal.title \(text(Self.directionKey(direction))) \(distanceText(meters))"),
                               sub: text("mist.signal.sub"), priority: 2, hold: CYMist.Time.promptSignal))
            case let .coach(step):
                coach(step)
            }
        }
        // Old effects drop off once they have played.
        effects.removeAll { now.timeIntervalSince($0.start) > $0.duration + 0.5 }
    }

    private func solvedMoment(kind: MistRiddleKind, riddle: MistRiddle?) {
        CYHaptics.success.play()
        stamp = MistStampMoment(glyph: "mist_glyph_riddle", color: CYMist.paper, title: text("mist.slam.riddle"),
                                sub: riddle.map { riddleText($0) })
        let line: String
        switch kind {
        case .name: line = text("mist.riddle.name.solved \(riddle?.province ?? "")")
        case .loop: line = text("mist.riddle.loop.solved")
        case .dead: line = text("mist.riddle.dead.solved")
        }
        say(MistPrompt(icon: .cat, title: line, sub: text("mist.riddle.crossed"), priority: 3))
        save()
    }

    private func coach(_ step: Int) {
        queue.removeAll { $0.coach != nil }
        switch step {
        case 0, 1, 2:
            let p = MistPrompt(icon: .cat, title: coachTitle(step), sub: coachSub(step), priority: 0, coach: "\(step + 1)/3", hold: .infinity)
            prompt = p; promptUntil = nil
        default:
            if prompt?.coach != nil { prompt = nil }
            say(MistPrompt(icon: .cat, title: text("mist.coach.done"), sub: text("mist.coach.done.sub"), priority: 3, hold: CYMist.Time.promptCoachDone))
        }
    }

    /// `say`: unprompted guide lines stop after six per walk; a higher priority replaces a showing prompt.
    private func say(_ p: MistPrompt) {
        if p.isGuide {
            guard var engine else { return }
            guard engine.spendGuideLine(priority: p.priority) else { return }
            self.engine = engine
        }
        queue.append(p)
        queue.sort { $0.priority > $1.priority }
        if prompt == nil || (prompt?.coach == nil && p.priority > (prompt?.priority ?? 0)) { nextPrompt() }
    }
    private func nextPrompt() {
        if prompt?.coach != nil, promptUntil == nil { return }
        prompt = queue.isEmpty ? nil : queue.removeFirst()
        promptUntil = prompt.map { $0.hold.isFinite ? Date().addingTimeInterval($0.hold) : Date.distantFuture }
    }

    // MARK: Copy

    private func coachTitle(_ step: Int) -> String {
        switch step {
        case 0: return text("mist.coach.0.title")
        case 1: return text("mist.coach.1.title")
        default: return text("mist.coach.2.title")
        }
    }
    private func coachSub(_ step: Int) -> String {
        switch step {
        case 0: return text("mist.coach.0.sub")
        case 1: return text("mist.coach.1.sub")
        default: return text("mist.coach.2.sub")
        }
    }

    func text(_ key: String.LocalizationValue) -> String { appLocalized(key, locale: locale) }

    func riddleText(_ r: MistRiddle) -> String {
        switch r.kind {
        case .name: return text("mist.riddle.name.text")
        case .loop: return text("mist.riddle.loop.text")
        case .dead: return text("mist.riddle.dead.text")
        }
    }
    func riddleHint(_ r: MistRiddle) -> String {
        switch r.kind {
        case .name: return text("mist.riddle.name.hint \(String((r.province ?? "").prefix(1)))")
        case .loop: return text("mist.riddle.loop.hint")
        case .dead: return text("mist.riddle.dead.hint")
        }
    }
    static func tierKey(_ tier: Int) -> String.LocalizationValue {
        switch tier {
        case 0: return "mist.tier.0"
        case 1: return "mist.tier.1"
        case 2: return "mist.tier.2"
        case 3: return "mist.tier.3"
        default: return "mist.tier.none"
        }
    }
    static func directionKey(_ d: Int) -> String.LocalizationValue {
        switch d {
        case 0: return "mist.dir.0"
        case 1: return "mist.dir.1"
        case 2: return "mist.dir.2"
        case 3: return "mist.dir.3"
        case 4: return "mist.dir.4"
        case 5: return "mist.dir.5"
        case 6: return "mist.dir.6"
        default: return "mist.dir.7"
        }
    }
    /// `fmtM`: under 1 km in 5 m steps (at least 5), else kilometres with one decimal.
    func distanceText(_ m: Double) -> String {
        if m < 1000 { return text("mist.meters \(max(5, Int((m / 5).rounded()) * 5))") }
        return text("mist.km \(String(format: "%.1f", m / 1000))")
    }

    /// The display name of a find (`name`).
    func name(of f: MistFind) -> String {
        switch f.type {
        case .place: return f.placeName ?? ""
        case .sign: return f.street ?? ""
        case .letter: return text("mist.find.letterName \(f.street ?? text("mist.find.thisCorner"))")
        case .object:
            let kind = kindName(f.kind)
            if f.kind == .doorplate, let number = f.number { return text("mist.find.doorplate \(f.street ?? "") \(number)") }
            return text("mist.find.objectName \(f.street ?? "") \(kind)")
        }
    }
    func kindName(_ kind: MistObjectKind?) -> String {
        switch kind {
        case .cat?: return text("mist.kind.cat")
        case .doorplate?: return text("mist.kind.doorplate")
        case .leaf?: return text("mist.kind.leaf")
        case .manhole?: return text("mist.kind.manhole")
        case .mailbox?: return text("mist.kind.mailbox")
        case .window?: return text("mist.kind.window")
        case .bike?: return text("mist.kind.bike")
        case nil: return ""
        }
    }
    /// The reveal's front label (`lab`).
    func label(of f: MistFind) -> String {
        switch f.type {
        case .place: return text("mist.reveal.label.stamp")
        case .letter: return text("mist.reveal.label.letter")
        case .sign: return text("mist.reveal.label.sign")
        case .object: return kindName(f.kind)
        }
    }
    /// The reveal's back line.
    func line(of f: MistFind) -> String {
        switch f.type {
        case .place: return text("mist.line.stamp")
        case .letter: return text("mist.line.letter")
        case .sign: return text("mist.line.sign")
        case .object:
            let second = f.lineIndex == 1
            switch f.kind {
            case .cat?: return second ? text("mist.line.cat.2") : text("mist.line.cat.1")
            case .doorplate?: return second ? text("mist.line.doorplate.2") : text("mist.line.doorplate.1")
            case .leaf?: return second ? text("mist.line.leaf.2") : text("mist.line.leaf.1")
            case .manhole?: return second ? text("mist.line.manhole.2") : text("mist.line.manhole.1")
            case .mailbox?: return second ? text("mist.line.mailbox.2") : text("mist.line.mailbox.1")
            case .window?: return second ? text("mist.line.window.2") : text("mist.line.window.1")
            case .bike?: return second ? text("mist.line.bike.2") : text("mist.line.bike.1")
            case nil: return ""
            }
        }
    }
    /// Where a find belongs (street, else district).
    func home(of f: MistFind) -> String? {
        if let street = f.street, !street.isEmpty { return street }
        guard let engine, let world = engine.world, let d = world.district(of: engine.plane.point(f.geo)) else { return nil }
        return d < world.districtNames.count ? world.districtNames[d] : nil
    }

    /// The settlement story (`endWalk`).
    func story(_ r: MistWalkResult) -> String {
        let from = r.fromStreet ?? text("mist.story.fromFallback")
        let to = r.toStreet ?? text("mist.story.toFallback")
        var bits: [String] = []
        if !r.streets.isEmpty { bits.append(text("mist.story.streets \(r.streets.prefix(2).joined(separator: text("mist.list.separator")))")) }
        if !r.loops.isEmpty { bits.append(text("mist.story.loops \(r.loops.count)")) }
        if r.cats > 0 { bits.append(text("mist.story.cats \(r.cats)")) }
        var out = text("mist.story.route \(from) \(to)")
        out += bits.isEmpty ? text("mist.story.nothing") : bits.joined(separator: text("mist.story.comma")) + text("mist.story.stop")
        if r.finds.isEmpty { out += text("mist.story.empty") }
        out += text("mist.story.end")
        return out
    }

    // MARK: Helpers

    static func now() -> Double { Date().timeIntervalSinceReferenceDate }

    /// `RoamPinCategory` to the prototype's category colours.
    static func category(of place: RoamPlace) -> String {
        switch RoamPinCategory(place: place) {
        case .merchant, .shop: return "shop"
        case .park: return "park"
        case .street: return "lane"
        case .landmark: return "landmark"
        }
    }
}


/// Feeds the live walk into the Mist model: the account scope, the phase, each accepted fix, the server places,
/// confirmed check-ins and the revealed cells. Nothing here changes the walk, the reveal upload or the settlement.
struct MistSessionHooks: ViewModifier {
    @ObservedObject var mist: MistSessionModel
    let enabled: Bool
    let phase: RoamLivePhase
    let fix: RoamCoordinate?
    let places: [RoamPlace]
    let shopKeys: [String]
    let poiIDs: [Int]
    let tiles: [String]
    let scopeKey: String?
    let locale: Locale
    let reduceMotion: Bool

    private var origin: MistGeo? {
        if let fix { return MistGeo(lat: fix.latitude, lng: fix.longitude) }
        guard let point = places.first(where: { $0.coordinate != nil })?.coordinate else { return nil }
        return MistGeo(lat: point.latitude, lng: point.longitude)
    }

    func body(content: Content) -> some View {
        if enabled {
            content
                .onAppear {
                    mist.locale = locale
                    mist.reduceMotion = reduceMotion
                    mist.configure(scopeKey: scopeKey, origin: origin)
                    mist.setPlaces(places)
                    if phase == .active || phase == .paused { mist.startWalk(origin: origin) }
                }
                .onChange(of: scopeKey) { _, key in mist.configure(scopeKey: key, origin: origin) }
                .onChange(of: locale) { _, value in mist.locale = value }
                .onChange(of: reduceMotion) { _, value in mist.reduceMotion = value }
                .onChange(of: phase) { _, value in
                    switch value {
                    case .active: mist.startWalk(origin: origin)
                    case .finished: mist.finishWalk()
                    case .paused: mist.breakPath(); mist.save()
                    default: break
                    }
                }
                .onChange(of: fix) { _, value in
                    guard phase == .active, let value else { return }
                    mist.configure(scopeKey: scopeKey, origin: origin)
                    mist.move(to: value)
                }
                .onChange(of: places) { _, value in mist.setPlaces(value) }
                .onChange(of: shopKeys) { _, value in mist.syncCheckins(shopKeys: value, poiIDs: poiIDs) }
                .onChange(of: poiIDs) { _, value in mist.syncCheckins(shopKeys: shopKeys, poiIDs: value) }
                .onChange(of: tiles.count) { _, _ in mist.recordTiles(tiles) }
        } else {
            content
        }
    }
}
