import Foundation

/// r17-L10 #11 location-triggered voice (foreground only, owner decision D2).
/// Same contract and rules as the mini program `pages/play/utils/walking-sync.js`:
/// accuracy gate, radius floor (half the accuracy), LANDMARK dwell with two in-circle fixes,
/// a global cooldown with a one-beat queue, queueing while narration is speaking, `nodeId`/`phase`
/// scope and `once` beats that persist across re-entry. Pure value type; no location or audio here.
public struct CorridorBeat: Equatable, Sendable {
    public enum Trigger: String, Sendable { case landmark = "LANDMARK", progress = "PROGRESS", dwell = "DWELL" }
    public enum Phase: String, Sendable {
        case enroute, station, after
        /// Also accepts L29's content-draft names: approach = enroute, arrival = station (same as the mini program / backend).
        public init?(wire: String) {
            switch wire.lowercased() {
            case "approach": self = .enroute
            case "arrival": self = .station
            default: self.init(rawValue: wire.lowercased())
            }
        }
    }
    public static let defaultCooldownSeconds: Double = 90
    public static let defaultMinAccuracyMeters: Double = 50
    public let id: String
    public let trigger: Trigger
    public let latitude: Double?
    public let longitude: Double?
    public let radiusMeters: Double
    public let bearing: Double?
    public let bearingTolerance: Double
    public let text: String
    public let fallbackText: String
    public let audioURL: String
    public let speaker: String
    public let dwellSeconds: Double
    public let landmarkDwellSeconds: Double
    public let progressMin: Double
    public let nodeID: String
    public let phase: Phase?
    public let cooldownSeconds: Double
    public let minAccuracyMeters: Double
    public let castID: String
    public let once: Bool
    public let aiVoice: Bool

    private static func number(_ value: PlayWireValue) -> Double? {
        switch value {
        case .integer(let v): return Double(v)
        case .number(let v): return v.isFinite ? v : nil
        case .string(let v): return Double(v.trimmingCharacters(in: .whitespaces)).flatMap { $0.isFinite ? $0 : nil }
        default: return nil
        }
    }
    private static func string(_ value: PlayWireValue) -> String { (value.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    public init?(_ row: PlayWireValue, index: Int) {
        guard row.object != nil else { return nil }
        let type = Self.string(row["triggerType"]).uppercased()
        trigger = Trigger(rawValue: type) ?? .landmark
        let firstText = ["text", "subtitle", "content", "line"].lazy.map { Self.string(row[$0]) }.first { !$0.isEmpty } ?? ""
        text = firstText
        fallbackText = Self.string(row["fallbackText"]).isEmpty ? Self.string(row["fallbackSubtitle"]) : Self.string(row["fallbackText"])
        audioURL = Self.string(row["audioUrl"]).isEmpty ? Self.string(row["voice"]) : Self.string(row["audioUrl"])
        guard !text.isEmpty || !fallbackText.isEmpty || !audioURL.isEmpty else { return nil }
        let rawID = Self.string(row["id"])
        id = rawID.isEmpty ? "beat_\(index)" : rawID
        latitude = Self.number(row["lat"]); longitude = Self.number(row["lng"])
        let radius = Self.number(row["radiusM"]); radiusMeters = (radius ?? 0) > 0 ? radius! : 35
        bearing = Self.number(row["bearing"])
        let tolerance = Self.number(row["bearingTolerance"]); bearingTolerance = (tolerance ?? 0) > 0 ? tolerance! : 55
        speaker = Self.string(row["speaker"])
        let dwell = Self.number(row["dwellSec"])
        dwellSeconds = (dwell ?? 0) > 0 ? dwell! : 45
        landmarkDwellSeconds = trigger == .landmark && (dwell ?? 0) > 0 ? dwell! : 0
        progressMin = Self.number(row["progressMin"]) ?? 0.5
        let node = Self.number(row["nodeId"]); nodeID = node.flatMap { $0 > 0 && $0 < Double(Int.max) ? String(Int($0)) : nil } ?? ""   // a huge server number never traps
        phase = Phase(wire: Self.string(row["phase"]))
        let cooldown = Self.number(row["cooldownSec"]); cooldownSeconds = (cooldown ?? -1) >= 0 ? min(cooldown!, 3600) : Self.defaultCooldownSeconds
        let accuracy = Self.number(row["minAccuracyM"]); minAccuracyMeters = (accuracy ?? 0) > 0 ? accuracy! : Self.defaultMinAccuracyMeters
        let cast = Self.string(row["castId"])
        castID = cast.range(of: "^[a-z][a-z0-9_]{1,23}$", options: .regularExpression) != nil ? cast : ""   // cast id or L29 proposal (host…)
        once = row["once"].bool != false
        aiVoice = row["aiVoice"].bool == true
    }

    public static func parse(_ value: PlayWireValue) -> [CorridorBeat] {
        (value.array ?? []).enumerated().compactMap { CorridorBeat($0.element, index: $0.offset) }
    }
}

public struct CorridorFix: Sendable {
    public var latitude: Double?
    public var longitude: Double?
    public var heading: Double?
    public var accuracy: Double?
    public var progress: Double?
    /// Seconds on any monotonic clock.
    public var now: TimeInterval
    public var targetNodeID: String = ""
    public var doneNodeIDs: Set<String> = []
    /// Story narration is speaking: queue instead of talking over it.
    public var busy = false
    public init(latitude: Double?, longitude: Double?, heading: Double? = nil, accuracy: Double? = nil,
                progress: Double? = nil, now: TimeInterval, targetNodeID: String = "", doneNodeIDs: Set<String> = [], busy: Bool = false) {
        self.latitude = latitude; self.longitude = longitude; self.heading = heading; self.accuracy = accuracy
        self.progress = progress; self.now = now; self.targetNodeID = targetNodeID; self.doneNodeIDs = doneNodeIDs; self.busy = busy
    }
}

public struct CorridorHit: Equatable, Sendable {
    public let beat: CorridorBeat
    public let text: String
    public let aligned: Bool
}

public struct CorridorVoiceEngine: Sendable {
    public private(set) var beats: [CorridorBeat]
    public private(set) var firedIDs: Set<String>
    public private(set) var pending = ""
    private var inside: Set<String> = []
    private var landIn: [String: (since: TimeInterval, count: Int)] = [:]
    private var lastFix: (lat: Double, lng: Double)?
    private var anchor: (lat: Double, lng: Double, at: TimeInterval)?
    private var lastFireAt = -Double.infinity

    public init(beats: [CorridorBeat], fired: Set<String> = []) { self.beats = beats; self.firedIDs = fired }

    public static func haversine(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180, dLat = (lat2 - lat1) * rad, dLng = (lng2 - lng1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * rad) * cos(lat2 * rad) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * 6_371_000 * asin(min(1, sqrt(h)))
    }
    public static func bearing(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180, f1 = lat1 * rad, f2 = lat2 * rad, dl = (lng2 - lng1) * rad
        let y = sin(dl) * cos(f2), x = cos(f1) * sin(f2) - sin(f1) * cos(f2) * cos(dl)
        return (atan2(y, x) * 180 / Double.pi + 360).truncatingRemainder(dividingBy: 360)
    }
    /// Subtitle hold: max(4 s, 0.25 s per character), at most 15 s; audio end closes it earlier.
    public static func cueDuration(_ text: String) -> TimeInterval { min(15, max(4, Double(text.count) * 0.25)) }

    private static let directionPhrase = try? NSRegularExpression(
        pattern: "(?:在?你的?)?(?:左手边|右手边|左侧|右侧|左边|右边|左手|右手|正前方|前方|身后|背后)[，,、\\s]*")
    /// Walking the "wrong" way: use the fallback, or strip direction words so the line never lies.
    public static func resolveLine(_ beat: CorridorBeat, heading: Double?) -> (text: String, aligned: Bool) {
        let aligned: Bool = {
            guard let h = heading, h >= 0, let target = beat.bearing else { return true }
            let d = abs(((h - target).truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180)
            return d <= beat.bearingTolerance
        }()
        if aligned { return (beat.text.isEmpty ? beat.fallbackText : beat.text, true) }
        if !beat.fallbackText.isEmpty { return (beat.fallbackText, false) }
        let range = NSRange(beat.text.startIndex..., in: beat.text)
        var stripped = directionPhrase?.stringByReplacingMatches(in: beat.text, range: range, withTemplate: "") ?? beat.text
        while let first = stripped.first, "，,、 ".contains(first) { stripped.removeFirst() }
        return (stripped.trimmingCharacters(in: .whitespaces), false)
    }

    private func inScope(_ b: CorridorBeat, _ fix: CorridorFix) -> Bool {
        guard !b.nodeID.isEmpty else { return true }
        if b.phase == .after { return fix.doneNodeIDs.contains(b.nodeID) }
        return fix.targetNodeID == b.nodeID && !fix.doneNodeIDs.contains(b.nodeID)
    }

    /// nil = accuracy too poor to decide (do not consume, keep the queue).
    private mutating func hit(_ b: CorridorBeat, _ fix: CorridorFix, dwell: TimeInterval) -> Bool? {
        if b.trigger == .progress { return (fix.progress ?? -1) >= b.progressMin }
        if let acc = fix.accuracy, acc > b.minAccuracyMeters { return nil }
        if b.trigger == .dwell { return dwell >= b.dwellSeconds }
        guard let lat = fix.latitude, let lng = fix.longitude, let blat = b.latitude, let blng = b.longitude else { return false }
        let radius = max(b.radiusMeters, (fix.accuracy ?? 0) * 0.5)
        let isIn = Self.haversine(lat, lng, blat, blng) <= radius
        guard b.landmarkDwellSeconds > 0 else { return isIn }
        guard isIn else { landIn[b.id] = nil; return false }
        var state = landIn[b.id] ?? (since: fix.now, count: 0)
        state.count += 1; landIn[b.id] = state
        return state.count >= 2 && fix.now - state.since >= b.landmarkDwellSeconds
    }

    public mutating func update(_ fix: CorridorFix) -> CorridorHit? {
        guard !beats.isEmpty else { return nil }
        var heading = fix.heading
        if let lat = fix.latitude, let lng = fix.longitude {
            if (heading == nil || heading! < 0), let last = lastFix, Self.haversine(last.lat, last.lng, lat, lng) >= 6 {
                heading = Self.bearing(last.lat, last.lng, lat, lng)
            }
            if anchor == nil || Self.haversine(anchor!.lat, anchor!.lng, lat, lng) > 12 { anchor = (lat, lng, fix.now) }
            lastFix = (lat, lng)
        }
        let dwell = anchor.map { fix.now - $0.at } ?? 0
        var hits: [CorridorBeat] = []
        var pendingUnknown = false
        for b in beats where !firedIDs.contains(b.id) {
            guard inScope(b, fix) else { landIn[b.id] = nil; inside.remove(b.id); continue }
            guard let h = hit(b, fix, dwell: dwell) else { if b.id == pending { pendingUnknown = true }; continue }
            if !b.once {
                if !h { inside.remove(b.id); continue }
                if inside.contains(b.id) { continue }
            }
            if h { hits.append(b) }
        }
        if !pending.isEmpty, !pendingUnknown, !hits.contains(where: { $0.id == pending }) { pending = "" }
        if pendingUnknown { return nil }
        guard let b = hits.first(where: { $0.id == pending }) ?? hits.first else { return nil }
        if fix.busy || fix.now - lastFireAt < b.cooldownSeconds {
            if pending.isEmpty { pending = b.id }
            return nil
        }
        pending = ""; lastFireAt = fix.now
        if b.once { firedIDs.insert(b.id) } else { inside.insert(b.id) }
        let line = Self.resolveLine(b, heading: heading)
        guard !line.text.isEmpty || !b.audioURL.isEmpty else { return nil }
        return CorridorHit(beat: b, text: line.text, aligned: line.aligned)
    }
}
