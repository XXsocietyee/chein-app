import Foundation

// O9 (wave-1224) — location privacy. Pure Foundation so it runs under `swift test` on macOS and in the app.
//
// Four parts, each one small and testable:
//  1. `LocationAccess` + `LocationPromptGate` + `LocationNoLocationPath`: every feature that uses location has a
//     working path when permission is denied or Precise is off, and the system prompt is never asked in a loop.
//  2. `TeamAreaShareSession`: the team-sync share state machine. Stop means stop — ending the roam/run, leaving the
//     team, revoking permission, an account change or expiry ends recording and sharing in the same call.
//  3. `CoarseArea`: what leaves the phone for team sync is a coarse area cell centre, never a fix or a trail.
//  4. `RoamProgressWritePolicy`: only the player's own device fixes may write city fog / roam progress.
//  5. `TeamShareLatencyFixture`: a virtual-clock measurement of end-to-end visibility latency for team sync.

// MARK: 1. Access, prompt gate, no-location paths

/// What the app may do with location right now. Built from `CLAuthorizationStatus` + `CLAccuracyAuthorization`
/// in the app layer (see `LocationAccess.make`), so the rules here never import CoreLocation.
public enum LocationAccess: String, Equatable, Sendable, CaseIterable {
    /// The system prompt has not been answered yet.
    case notDetermined
    /// The player said no (or turned it off for this app in Settings).
    case denied
    /// Parental controls / MDM: the player cannot change it either.
    case restricted
    /// Location Services is off for the whole phone.
    case servicesOff
    /// When-In-Use granted, Precise off (about 1–3 km, iOS 14+).
    case approximate
    /// When-In-Use (or Always) granted with Precise on.
    case precise

    /// Raw values mirror `CLAuthorizationStatus` (0 notDetermined, 1 restricted, 2 denied, 3 always, 4 whenInUse)
    /// and `CLAccuracyAuthorization` (0 full, 1 reduced).
    public static func make(servicesEnabled: Bool, authorizationRawValue: Int32, accuracyRawValue: Int) -> LocationAccess {
        guard servicesEnabled else { return .servicesOff }
        switch authorizationRawValue {
        case 0: return .notDetermined
        case 1: return .restricted
        case 2: return .denied
        case 3, 4: return accuracyRawValue == 0 ? .precise : .approximate
        default: return .denied
        }
    }

    public var isGranted: Bool { self == .precise || self == .approximate }
    /// The system can still show its prompt. Every other non-granted state needs Settings (or nothing, if restricted).
    public var canPrompt: Bool { self == .notDetermined }
    /// The player can fix this in Settings themselves. Restricted cannot be changed by the player.
    public var settingsCanFix: Bool { self == .denied || self == .servicesOff }
}

/// Features that read location. The no-location matrix below is the single place that says what each one does
/// without location, so a page never invents its own dead end.
public enum LocationFeature: String, CaseIterable, Sendable {
    /// Free roam: fog, distance, places.
    case roam
    /// A play / city-orienteering run: arrival checks at a stop.
    case playArrival
    /// City stamp / passport archive (stamping a place you are at).
    case cityStamp
    /// Nearby places and teams.
    case nearby
    /// The home city chip.
    case homeCity
    /// Team sync: showing my coarse area to my team during a run.
    case teamShare
}

/// The working path a feature offers for a given access state.
public enum LocationNoLocationPath: Equatable, Sendable {
    /// Full live behaviour.
    case live
    /// Live, but at area level only (Precise off). Results must not claim a metre-level answer.
    case liveApproximate
    /// The player picks the place by hand on the map / from a list (home city, nearby, roam start point).
    case manualPlacePick
    /// The place is archived without a location proof (photo + chosen place); it never counts as "visited here".
    case archiveWithoutLocation
    /// Roam runs as a walk without a trace: no fog reveal, no distance, nothing recorded or uploaded.
    case roamWithoutTrace
    /// Arrival is confirmed by the stop's code / QR / a staff check instead of GPS.
    case arriveByCode
    /// Nothing is shared; the team still sees everything else (progress, chat).
    case notShared
}

public enum LocationNoLocationMatrix {
    /// What `feature` does under `access`. `notDetermined` returns the fallback too: the page shows the fallback
    /// and offers the system prompt only from an explicit tap (see `LocationPromptGate`).
    public static func path(_ feature: LocationFeature, _ access: LocationAccess) -> LocationNoLocationPath {
        switch (feature, access) {
        case (_, .precise): return .live
        // Precise off still gives a city-level fix: enough for the home city, nearby lists and a coarse team area.
        case (.homeCity, .approximate), (.nearby, .approximate), (.teamShare, .approximate): return .liveApproximate
        // Fog cells are 60 m and arrival radii are tens of metres: a 1–3 km fix would reveal or arrive falsely.
        case (.roam, .approximate): return .roamWithoutTrace
        case (.playArrival, .approximate): return .arriveByCode
        case (.cityStamp, .approximate): return .archiveWithoutLocation
        case (.roam, _): return .roamWithoutTrace
        case (.playArrival, _): return .arriveByCode
        case (.cityStamp, _): return .archiveWithoutLocation
        case (.nearby, _), (.homeCity, _): return .manualPlacePick
        case (.teamShare, _): return .notShared
        }
    }
}

/// What a location button does when the player taps it.
public enum LocationPromptDecision: Equatable, Sendable {
    /// Ask the system (only ever while `notDetermined`, only from a tap, once per feature per launch).
    case systemPrompt
    /// Precise is off and this feature needs it: ask iOS for temporary full accuracy once per feature per launch.
    case temporaryFullAccuracy(purposeKey: String)
    /// Open this app's page in Settings (`UIApplication.openSettingsURLString`). Never automatic.
    case openSettings
    /// Use the fallback path without asking anything.
    case useFallback
}

/// Never re-prompt in a loop. The system prompt shows at most once anyway, but a primer → prompt → primer loop,
/// or a Settings jump on every appear, is the bug this gate prevents.
public struct LocationPromptGate: Equatable, Sendable {
    public private(set) var prompted: Set<String> = []
    public private(set) var fullAccuracyAsked: Set<String> = []
    public init() {}

    /// Temporary-full-accuracy purpose keys must match `NSLocationTemporaryUsageDescriptionDictionary`.
    public static func fullAccuracyPurpose(_ feature: LocationFeature) -> String? {
        switch feature {
        case .roam: return "RoamFog"
        case .playArrival: return "PlayArrival"
        case .cityStamp: return "CityStamp"
        case .nearby, .homeCity, .teamShare: return nil
        }
    }

    /// `userInitiated` is false for onAppear / task / scene-phase callers: they only ever get `.useFallback`.
    public mutating func decide(_ feature: LocationFeature, access: LocationAccess, userInitiated: Bool) -> LocationPromptDecision {
        guard userInitiated else { return .useFallback }
        switch access {
        case .precise: return .useFallback
        case .notDetermined:
            if prompted.contains(feature.rawValue) { return .useFallback }
            prompted.insert(feature.rawValue)
            return .systemPrompt
        case .approximate:
            guard let purpose = Self.fullAccuracyPurpose(feature) else { return .useFallback }
            if fullAccuracyAsked.contains(purpose) { return .openSettings }
            fullAccuracyAsked.insert(purpose)
            return .temporaryFullAccuracy(purposeKey: purpose)
        case .denied, .servicesOff: return .openSettings
        case .restricted: return .useFallback
        }
    }
}

// MARK: 3. Coarse areas

/// A coarse area: the centre of a fixed grid cell. Everything team sync sends or shows is one of these.
/// The grid is fixed in degrees (not centred on the player), so two fixes in the same cell are indistinguishable
/// and a centre never moves with the player inside a cell.
public struct CoarseArea: Hashable, Sendable {
    /// Cell edge in metres. 500 m ≈ "near this stop / this block", the prototype's "…附近" wording.
    public static let defaultCellMeters = 500.0
    public let row: Int
    public let column: Int
    public let cellMeters: Double

    public init?(latitude: Double, longitude: Double, cellMeters: Double = CoarseArea.defaultCellMeters) {
        guard latitude.isFinite, longitude.isFinite, (-85...85).contains(latitude), (-180...180).contains(longitude),
              cellMeters >= 100 else { return nil }
        let latStep = cellMeters / 111_320
        let row = Int(floor(latitude / latStep))
        // Longitude step is fixed per latitude row (from the row's centre), so a row has one width.
        let rowCentre = (Double(row) + 0.5) * latStep
        let lngStep = latStep / max(cos(rowCentre * .pi / 180), 0.05)
        self.row = row
        self.column = Int(floor(longitude / lngStep))
        self.cellMeters = cellMeters
    }

    private var latStep: Double { cellMeters / 111_320 }
    private var lngStep: Double { latStep / max(cos(((Double(row) + 0.5) * latStep) * .pi / 180), 0.05) }
    public var centreLatitude: Double { (Double(row) + 0.5) * latStep }
    public var centreLongitude: Double { (Double(column) + 0.5) * lngStep }
    public var centre: TeamTrailPoint { TeamTrailPoint(latitude: centreLatitude, longitude: centreLongitude) }

    /// The latest area of a walked trail, or nil when there is no usable point. Only the newest point counts:
    /// a trail of areas would still be a route.
    public static func latest(of points: [TeamTrailPoint], cellMeters: Double = CoarseArea.defaultCellMeters) -> CoarseArea? {
        for point in points.reversed() {
            if let area = CoarseArea(latitude: point.latitude, longitude: point.longitude, cellMeters: cellMeters) { return area }
        }
        return nil
    }
}

// MARK: 2. Team area share session (state machine)

/// Why sharing ended. Every reason ends recording and sharing in the same transition.
public enum TeamShareStopReason: String, Equatable, Sendable, CaseIterable {
    case playerStopped, leftTeam, runEnded, permissionRevoked, expired, accountChanged, serverEnded
}

/// Side effects the host performs, in order, for one transition. The host never decides these itself.
public enum TeamShareEffect: Equatable, Sendable {
    /// Start the foreground sampler (never requests permission, never background).
    case startSampling
    /// Stop the sampler now (CLLocationManager.stopUpdatingLocation, delegate nil).
    case stopSampling
    /// Drop every buffered fix and area on the phone. After this nothing can be read back.
    case purgeLocal
    /// Tell the server: consent off + drop my shared area (`finished: true`). Retried until confirmed.
    case revokeOnServer
    /// Upload this coarse area (one point, never a trail).
    case upload(CoarseArea)
    /// Clear teammates' areas from the screen.
    case hidePeers
}

public struct TeamAreaShareSession: Equatable, Sendable {
    /// Short expiry: sharing ends by itself after 30 minutes unless the player renews it with a tap.
    public static let defaultTTL: TimeInterval = 30 * 60

    public enum Phase: Equatable, Sendable {
        /// Not sharing; nothing recorded.
        case off
        /// I said yes; the server has not confirmed that at least one teammate also said yes. Nothing uploads
        /// and nothing shows until both sides consent.
        case awaitingPeer(expiresAt: Date)
        /// Both sides consented; my coarse area uploads and teammates' coarse areas show, until `expiresAt`.
        case sharing(expiresAt: Date)
        /// Ended. Recording and sharing are off; local data purged; server revoke pending until confirmed.
        case ended(TeamShareStopReason)
    }

    public private(set) var phase: Phase = .off
    /// True between an end and the server confirming the revoke. While true the host keeps retrying the revoke.
    public private(set) var revokePending = false
    public private(set) var lastUploaded: CoarseArea?
    public let ttl: TimeInterval

    public init(ttl: TimeInterval = TeamAreaShareSession.defaultTTL) { self.ttl = min(max(ttl, 60), 2 * 60 * 60) }

    /// The sampler may run. Only while sharing with mutual consent, or waiting for it (so the first area is ready).
    public var isRecording: Bool {
        switch phase { case .awaitingPeer, .sharing: return true; case .off, .ended: return false }
    }
    /// My area may leave the phone.
    public var isUploading: Bool { if case .sharing = phase { return true }; return false }
    /// Teammates' areas may be shown (reciprocal: only while I share too).
    public var showsPeers: Bool { isUploading }
    /// The "sharing" indicator must be visible whenever anything is recorded or shared.
    public var showsIndicator: Bool { isRecording }
    public var expiresAt: Date? {
        switch phase { case .awaitingPeer(let at), .sharing(let at): return at; case .off, .ended: return nil }
    }
    public func remaining(now: Date) -> TimeInterval? { expiresAt.map { max(0, $0.timeIntervalSince(now)) } }

    /// The player turned sharing on (or renewed it). Requires a granted permission; approximate is enough.
    public mutating func optIn(now: Date, access: LocationAccess, peerConsented: Bool) -> [TeamShareEffect] {
        guard access.isGranted else { return [] }
        let until = now.addingTimeInterval(ttl)
        let wasRecording = isRecording
        phase = peerConsented ? .sharing(expiresAt: until) : .awaitingPeer(expiresAt: until)
        revokePending = false
        return wasRecording ? [] : [.startSampling]
    }

    /// The server's view of mutual consent (`share` true and at least one consenting teammate) changed.
    public mutating func peerConsent(_ consented: Bool, now: Date) -> [TeamShareEffect] {
        switch phase {
        case .awaitingPeer(let at) where consented:
            if now >= at { return stop(.expired) }
            phase = .sharing(expiresAt: at); return []
        case .sharing(let at) where !consented:
            phase = .awaitingPeer(expiresAt: at); lastUploaded = nil; return [.hidePeers]
        default: return []
        }
    }

    /// A sampler fix arrived. Returns the upload effect only when sharing, not expired, and the area changed.
    public mutating func sample(_ points: [TeamTrailPoint], now: Date, access: LocationAccess) -> [TeamShareEffect] {
        if let reason = endReason(now: now, access: access) { return stop(reason) }
        guard isUploading, let area = CoarseArea.latest(of: points), area != lastUploaded else { return [] }
        lastUploaded = area
        return [.upload(area)]
    }

    /// The periodic check (each sync tick, each scene activation): expiry and permission are enforced here too,
    /// so they stop sharing even when no new fix arrives.
    public mutating func tick(now: Date, access: LocationAccess) -> [TeamShareEffect] {
        if let reason = endReason(now: now, access: access) { return stop(reason) }
        return []
    }

    /// Stop means stop: one transition, every effect. Idempotent: stopping twice emits nothing new.
    public mutating func stop(_ reason: TeamShareStopReason) -> [TeamShareEffect] {
        switch phase {
        case .off, .ended:
            return []
        case .awaitingPeer, .sharing:
            phase = .ended(reason)
            lastUploaded = nil
            revokePending = reason != .serverEnded
            var effects: [TeamShareEffect] = [.stopSampling, .purgeLocal, .hidePeers]
            if revokePending { effects.append(.revokeOnServer) }
            return effects
        }
    }

    /// The server's `expiresAt` for this share. It may end sharing sooner than the local limit, never later: the
    /// local limit (`ttl` from the player's own yes) always wins when the server's time is longer or missing.
    public mutating func serverExpiry(_ at: Date?, now: Date) -> [TeamShareEffect] {
        guard let at, let local = expiresAt, at < local else { return [] }
        switch phase {
        case .awaitingPeer: phase = .awaitingPeer(expiresAt: at)
        case .sharing: phase = .sharing(expiresAt: at)
        case .off, .ended: return []
        }
        return now >= at ? stop(.expired) : []
    }

    /// An upload failed: the same area goes again on the next tick.
    public mutating func forgetLastUpload() { lastUploaded = nil }

    /// The server confirmed the revoke (consent off and my area dropped).
    public mutating func revokeConfirmed() { revokePending = false }

    private func endReason(now: Date, access: LocationAccess) -> TeamShareStopReason? {
        guard isRecording else { return nil }
        if !access.isGranted { return .permissionRevoked }
        if let at = expiresAt, now >= at { return .expired }
        return nil
    }
}

// MARK: 4. City fog / roam progress write policy

/// Where a coordinate came from. Only `ownDeviceRoamFix` may write fog or roam progress.
public enum LocationSampleSource: String, Equatable, Sendable, CaseIterable {
    /// The player's own CLLocationManager fix taken by the roam session hold.
    case ownDeviceRoamFix
    /// The player's own fix taken for a play / orienteering run (arrival only).
    case ownDevicePlayFix
    /// A coarse area received from a teammate or the studio/director live board.
    case teamPeerArea
    /// My own coarse area being shared to the team or studio (area sharing).
    case studioAreaShare
    /// A place the player picked by hand (no-location mode).
    case manualPlacePick
    /// A personal location share sample (one-off share to a friend).
    case personalShare
}

public enum RoamProgressWritePolicy {
    /// City fog, roam distance, roam tiles and city progress.
    public static func mayWriteFog(_ source: LocationSampleSource) -> Bool { source == .ownDeviceRoamFix }
    public static func mayWriteRoamProgress(_ source: LocationSampleSource) -> Bool { source == .ownDeviceRoamFix }
}

// MARK: 5. Latency fixture (virtual clock)

/// End-to-end visibility latency for team sync: from the moment a sender's area changes to the moment another
/// teammate's screen shows it. Both phones run the real loop shape (`TeamTrailModel.interval`, backoff to
/// `maxInterval`) against an in-memory server on a virtual clock. The number reported is measured from this
/// simulation, not derived from the poll interval alone.
public struct TeamShareLatencyFixture: Sendable {
    public struct Report: Equatable, Sendable {
        public let samples: Int
        public let p50: TimeInterval
        public let p95: TimeInterval
        public let max: TimeInterval
        public let mean: TimeInterval
    }

    public var interval: TimeInterval
    public var oneWayNetwork: TimeInterval
    public var serverProcessing: TimeInterval
    /// Probability a sync fails (each failure doubles the wait, capped at `maxInterval`).
    public var failureRate: Double
    public var maxInterval: TimeInterval
    public var seed: UInt64

    public init(interval: TimeInterval = 12, oneWayNetwork: TimeInterval = 0.15, serverProcessing: TimeInterval = 0.05,
                failureRate: Double = 0, maxInterval: TimeInterval = 60, seed: UInt64 = 0x09_1224) {
        self.interval = interval; self.oneWayNetwork = oneWayNetwork; self.serverProcessing = serverProcessing
        self.failureRate = failureRate; self.maxInterval = maxInterval; self.seed = seed
    }

    /// Runs `runs` independent sender/receiver pairs with random phases and one area change each.
    public func measure(runs: Int = 2_000) -> Report {
        var rng = SplitMix64(seed: seed)
        var latencies: [TimeInterval] = []
        latencies.reserveCapacity(runs)
        for _ in 0..<runs {
            let senderTicks = schedule(start: rng.unit() * interval, rng: &rng)
            let receiverTicks = schedule(start: rng.unit() * interval, rng: &rng)
            let change = 120 + rng.unit() * 60 // area changes at a random moment two to three minutes in
            // Sender: first successful tick at/after the change uploads; the server stores it after the request lands.
            guard let upload = senderTicks.first(where: { $0.time >= change && $0.ok }) else { continue }
            let stored = upload.time + oneWayNetwork + serverProcessing
            // Receiver: first successful tick whose request reaches the server after the store sees it;
            // the screen updates when that reply arrives.
            guard let read = receiverTicks.first(where: { $0.ok && $0.time + oneWayNetwork >= stored }) else { continue }
            let shown = read.time + oneWayNetwork + serverProcessing + oneWayNetwork
            latencies.append(shown - change)
        }
        latencies.sort()
        func pct(_ p: Double) -> TimeInterval {
            guard !latencies.isEmpty else { return .infinity }
            return latencies[min(latencies.count - 1, Int((Double(latencies.count - 1) * p).rounded()))]
        }
        let mean = latencies.isEmpty ? .infinity : latencies.reduce(0, +) / Double(latencies.count)
        return Report(samples: latencies.count, p50: pct(0.5), p95: pct(0.95), max: latencies.last ?? .infinity, mean: mean)
    }

    private func schedule(start: TimeInterval, rng: inout SplitMix64) -> [(time: TimeInterval, ok: Bool)] {
        var ticks: [(time: TimeInterval, ok: Bool)] = []
        var t = start, wait = interval
        while t < 600 {
            let ok = rng.unit() >= failureRate
            ticks.append((time: t, ok: ok))
            wait = ok ? interval : min(wait * 2, maxInterval)
            t += wait
        }
        return ticks
    }
}

/// Deterministic RNG for fixtures (no `SystemRandomNumberGenerator`, so runs are repeatable).
public struct SplitMix64: Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
