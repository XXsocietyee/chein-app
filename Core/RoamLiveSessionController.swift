import Foundation

/// One tile the walk first saw in this process, with the device time it was collected.
/// The durable journal never stores these times.
public struct RoamSettledTileRecord: Equatable, Sendable {
    public let tile: String
    public let collectedAt: Int64
    public init(tile: String, collectedAt: Int64) {
        self.tile = tile
        self.collectedAt = collectedAt
    }
}

/// The finished walk's session-record batch. Present only while the in-memory finish route is.
public struct RoamSettledSessionArchive: Equatable, Sendable {
    public let sessionID: Int
    public let clientSessionKey: String
    public let records: [RoamSettledTileRecord]
    public init(sessionID: Int, clientSessionKey: String, records: [RoamSettledTileRecord]) {
        self.sessionID = sessionID
        self.clientSessionKey = clientSessionKey
        self.records = records
    }
}

/// Foreground state machine; an active walk continues in the background only while its provider holds a
/// session background hold (OWN-D-07). Opening a screen performs no location/network work.
/// Uncertain writes survive cancellation/relaunch; recovery is read-only and never awards locally.
@MainActor public final class RoamLiveSessionController {
    public private(set) var phase: RoamLivePhase = .ready
    public private(set) var record: RoamLiveRecord?
    public private(set) var settlement: RoamSessionFact?
    public private(set) var completedHistory: RoamFinishedHistoryReference?
    public private(set) var places: [RoamPlace] = []
    public private(set) var registeredShops: [RoamRouteNode] = []
    public private(set) var placesReadError: Error?
    public private(set) var registeredShopsReadError: Error?
    public var placesReadFailed: Bool { placesReadError != nil }
    public var registeredShopsReadFailed: Bool { registeredShopsReadError != nil }
    private var placesWereRead = false, registeredShopsWereRead = false
    /// Both nearby sources answered at least once for this walk: only then an empty list means that nothing is near.
    public var nearbyWasRead: Bool { placesWereRead && registeredShopsWereRead }
    private func forgetNearbyRead() { lastPlaces = nil; placesWereRead = false; registeredShopsWereRead = false }
    public var nearbyReadFailed: Bool { placesReadFailed || registeredShopsReadFailed }
    public private(set) var track: [RoamHistoryPoint] = []
    public private(set) var lastFix: RoamDeviceFix?
    public private(set) var error: Error?
    /// The last tile upload of a walk under way got no answer. The walk goes on; the tiles wait in the record and go again.
    public private(set) var uploadError: Error?
    public private(set) var presenceError = false
    public private(set) var presenceEnabled = false
    /// ROAM-r11-7: the shop this walk just found for the first time; the screen clears it after showing the card.
    public private(set) var firstShopDiscovery: RoamPlace?
    public func consumeFirstShopDiscovery() { firstShopDiscovery = nil; changed() }
    public private(set) var foreground = true
    public private(set) var busy = false
    public var onChange: (() -> Void)?
    /// Lock Screen / Dynamic Island mirror of this walk. Display only; it never drives the walk.
    public weak var liveActivity: (any QuestLiveActivityPublishing)?
    private var liveActivityContent: QuestLiveActivityContent?
    /// Records the server `roam_location` AGREE for an explicit local acceptance (E2E-20261112 F3). It runs on every
    /// start before the first `/api/roam/reveal` and must be idempotent; a failure leaves the walk unstarted.
    public var locationConsent: (@MainActor () async throws -> Void)?
    public var isAvailable: Bool { service?.isAvailable == true && location != nil }
    public var presenceAvailable: Bool { service?.presenceAvailable == true }
    public var pendingActionCount: Int { record?.unresolvedActions.count ?? 0 }
    public var explorationPercent: Int { min(99, Int((Double(grid.count) / 400 * 100).rounded())) }
    private let service: (any RoamLiveServing)?
    /// A walk screen can be built before a service exists. Missing service is a refusal, not a crash.
    private func requireService() throws -> any RoamLiveServing {
        guard let service else { throw RoamLiveFailure.unavailable }
        return service
    }
    private let location: (any RoamDeviceLocationProviding)?
    private let journal: RoamLiveJournal
    private let history: RoamHistoryStore?
    private let now: () -> Date
    private let monotonicNow: () -> TimeInterval
    private var localElapsed: LocalElapsed?
    private struct LocalElapsed {
        let identity: RoamExperienceIdentity
        let clientSessionKey: String
        var clock: RoamForegroundElapsedClock
    }
    private var capturedFinishedRoute: FinishedRoute?
    private struct FinishedRoute {
        let identity: RoamExperienceIdentity
        let clientSessionKey: String
        let reference: RoamFinishedHistoryReference
        let points: [RoamHistoryPoint]
        let sessionRecords: [RoamSettledTileRecord]
    }
    private enum RetainedFinish { case unavailable, mismatch, ready(FinishedRoute) }
    private func retainedFinish() -> RetainedFinish {
        guard phase == .finished, foreground, !busy, isAvailable, record == nil,
              let identity = service?.identity, identity == boundIdentity,
              let reference = completedHistory, let fact = settlement,
              fact.hasCompleteSettlement, fact.sessionID == reference.serverSessionID else {
            capturedFinishedRoute = nil
            return .unavailable
        }
        guard let captured = capturedFinishedRoute, captured.identity == identity,
              captured.reference == reference, fact.clientSessionKey == captured.clientSessionKey else { return .mismatch }
        return .ready(captured)
    }
    /// Only points retained in this controller after a fully archived settlement.
    /// An empty result means no route is available, never a reconstructed or zero-distance walk.
    public var finishedRouteTrack: [RoamHistoryPoint]? {
        switch retainedFinish() {
        case .unavailable: return nil
        case .mismatch: return []
        case .ready(let route): return route.points
        }
    }
    /// Tiles this process saw, with their first-seen times. A restored walk has none: times are not invented.
    public var settledSessionArchive: RoamSettledSessionArchive? {
        guard case .ready(let route) = retainedFinish(), !route.sessionRecords.isEmpty else { return nil }
        return RoamSettledSessionArchive(sessionID: route.reference.serverSessionID,
                                          clientSessionKey: route.clientSessionKey, records: route.sessionRecords)
    }
    private var capturedPlaceMemory: CapturedPlaceMemory?
    private struct CapturedPlaceMemory {
        let identity: RoamExperienceIdentity
        let clientSessionKey: String
        let sessionID: Int
        let value: RoamLivePlaceMemory
    }
    /// Ephemeral text from one already committed discovery receipt. Reading never starts work.
    public var placeMemory: RoamLivePlaceMemory? {
        guard let memory = capturedPlaceMemory, isAvailable, foreground, phase == .active,
              service?.identity == memory.identity, boundIdentity == memory.identity,
              let record, record.scope.storageKey == memory.identity.scope.storageKey,
              record.clientSessionKey == memory.clientSessionKey, record.sessionID == memory.sessionID,
              !record.finishRequested, record.pendingWrite == nil,
              record.confirmedPOIIDs.contains(memory.value.poiID),
              !record.unresolvedActions.contains("poi:\(memory.value.poiID)") else { return nil }
        return memory.value
    }
    public func dismissPlaceMemory(id: UUID) {
        guard placeMemory?.id == id else { return }
        capturedPlaceMemory = nil; changed()
    }
    private let key: () -> String
    private var boundIdentity: RoamExperienceIdentity?
    /// 迷雾 Mist v2: this screen's account scope, which keys the device-local Mist ledger. Read only.
    public var experienceScopeKey: String? { boundIdentity?.scope.storageKey }
    private var generation = 0
    private var operation: UUID?
    /// The pulse that is only waiting for a location sample: nothing was sent or saved yet.
    private var samplingOperation: UUID?
    /// QA-502: a wait for GPS (up to the provider's 30 s) must not lock 暂停 / 结束漫游; a running read or write does.
    public var canStop: Bool { !busy || awaitsSample }
    private var awaitsSample: Bool { operation != nil && operation == samplingOperation }
    private struct UnstartedContinuation {
        let identity: RoamExperienceIdentity
        let generation: Int
        let snapshot: RoamUnstartedJournalSnapshot
    }
    private var unstartedContinuation: UnstartedContinuation?
    /// The server's answer that this exact record cannot go on: it has no such walk, or it ended the walk without a result.
    private struct ClosedWalk {
        let identity: RoamExperienceIdentity
        let generation: Int
        let record: RoamLiveRecord
    }
    private var closedWalk: ClosedWalk?
    private var previousFix: RoamDeviceFix?
    private var origin: RoamCoordinate?
    private var grid: Set<String> = []
    /// First-seen collection times for tiles of the current walk. Memory only; never written to the journal.
    private var tileSeenAt: [String: Int64] = [:]
    private var lastReveal: Date?
    private var revealFailedAt: Date?
    /// QA-108: a missed sample (poor/stale fix, provider timeout) is skipped; the walk pauses only once no fix was
    /// accepted for `sampleMissWindow` seconds. The distance anchor survives a skipped sample.
    public var sampleMissWindow: TimeInterval = RoamLiveSampleGate.defaultWindow
    private var sampleGate = RoamLiveSampleGate()
    private var lastPresence: Date?
    private var lastPlaces: Date?
    public init(service: (any RoamLiveServing)? = nil, location: (any RoamDeviceLocationProviding)? = nil,
                journal: RoamLiveJournal, history: RoamHistoryStore? = nil,
                now: @escaping () -> Date = Date.init,
                monotonicNow: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                key: @escaping () -> String = { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }) {
        self.service = service; self.location = location; self.journal = journal; self.history = history; self.now = now; self.monotonicNow = monotonicNow; self.key = key
    }
    /// Current owner for an explicit, local-only pause-and-browse presentation.
    public var localBrowseIdentity: RoamExperienceIdentity? {
        guard foreground, [.active, .paused].contains(phase), !busy, isAvailable,
              let current = service?.identity, current == boundIdentity,
              let record, record.scope.storageKey == current.scope.storageKey,
              !record.finishRequested, record.pendingWrite == nil else { return nil }
        return current
    }
    /// In-memory route samples for display only; an empty array does not reconstruct a recovered route.
    public var currentRouteTrack: [RoamHistoryPoint]? {
        guard foreground, [.active, .paused].contains(phase), !busy, isAvailable,
              let current = service?.identity, current == boundIdentity,
              let record, record.scope.storageKey == current.scope.storageKey,
              record.sessionID != nil, !record.finishRequested, record.pendingWrite == nil else { return nil }
        return track
    }
    /// Display-only time for this controller's newly started walk. Never restored from dates or journal metadata.
    public var localForegroundElapsedSeconds: Int? {
        guard localElapsedIsCurrent else { localElapsed = nil; return nil }
        guard foreground, [.active, .paused].contains(phase),
              record?.pendingWrite == nil, record?.finishRequested == false,
              var elapsed = localElapsed else { return nil }
        let seconds = elapsed.clock.seconds(at: monotonicNow())
        localElapsed = elapsed
        return seconds
    }
    private var localElapsedIsCurrent: Bool {
        guard let elapsed = localElapsed, let record, isAvailable,
              service?.identity == elapsed.identity, boundIdentity == elapsed.identity,
              record.scope.storageKey == elapsed.identity.scope.storageKey,
              record.clientSessionKey == elapsed.clientSessionKey else { return false }
        return true
    }
    private func startLocalElapsed(_ record: RoamLiveRecord) {
        guard let identity = boundIdentity, service?.identity == identity, isAvailable, foreground,
              let clock = RoamForegroundElapsedClock(now: monotonicNow()) else { localElapsed = nil; return }
        localElapsed = .init(identity: identity, clientSessionKey: record.clientSessionKey, clock: clock)
    }
    private func pauseLocalElapsed() {
        guard localElapsedIsCurrent, var elapsed = localElapsed else { localElapsed = nil; return }
        elapsed.clock.pause(at: monotonicNow()); localElapsed = elapsed
    }
    private func resumeLocalElapsed() {
        guard foreground, localElapsedIsCurrent, var elapsed = localElapsed else { localElapsed = nil; return }
        elapsed.clock.resume(at: monotonicNow()); localElapsed = elapsed
    }
    /// Uses the already supplied local store; no new transport, grant or factory setup.
    public func makeFinishedHistoryReader(offlineExample: Bool = false) -> RoamFinishedHistoryReader {
        RoamFinishedHistoryReader(store: history, offlineExample: offlineExample, currentIdentity: { [weak self] in
            guard let self, self.phase == .finished, self.completedHistory != nil, self.isAvailable,
                  let bound = self.boundIdentity, let current = self.service?.identity,
                  current.scope.storageKey == bound.scope.storageKey, current.epoch == bound.epoch else { return nil }
            return current
        }, completion: { [weak self] in self?.completedHistory })
    }
    public func prepare() {
        guard record == nil, phase != .finished else { return }
        boundIdentity = service?.identity
        guard isAvailable, let identity = boundIdentity else { phase = .unavailable; changed(); return }
        do { record = try journal.read(scope: identity.scope); phase = record == nil ? .ready : .recoveryRequired; error = nil }
        catch { self.error = error; phase = .recoveryRequired }
        changed()
    }
    /// QA-506: the session keeps one recorder, so a settled walk must be put away before the next one can start.
    /// Clears only this recorder's memory of it; the settled record stays in the history.
    public func startOver() {
        guard phase == .finished, !busy, record == nil else { return }
        capturedFinishedRoute = nil; completedHistory = nil; settlement = nil; firstShopDiscovery = nil
        localElapsed = nil; tileSeenAt = [:]; origin = nil; lastReveal = nil; lastPresence = nil
        forgetNearbyRead(); forgetUploadFailure()
        placesReadError = nil; registeredShopsReadError = nil
        phase = .unavailable
        prepare()
    }
    public func start(purposeAccepted: Bool, presenceAccepted: Bool = false) async {
        guard phase == .ready || phase == .locationDenied, record == nil else { return }
        guard purposeAccepted else { error = RoamLiveFailure.consentRequired; changed(); return }
        guard let token = begin() else { return }
        defer { end(token) }
        if let locationConsent {
            do { try await locationConsent() } catch {
                guard operation == token else { return }
                self.error = RoamLiveFailure.consentRequired; changed(); return
            }
            guard operation == token else { return }
        }
        do {
            try checkForeground(); guard let location, let identity = boundIdentity else { throw RoamLiveFailure.unavailable }
            phase = .acquiring; error = nil; changed()
            let fix = try await firstAcceptedFix(location, token: token)
            tileSeenAt = [:]; sampleGate.reset(); forgetNearbyRead(); forgetUploadFailure()
            let draft = RoamLiveRecord(scope: identity.scope, clientSessionKey: key(), startedAt: now())
            try journal.write(draft); record = draft
            presenceEnabled = presenceAccepted && presenceAvailable
            phase = .active; _ = try accumulate(fix)
            startLocalElapsed(draft)
            try await flushReveal(token)
            try await refreshPlaces(fix, token: token)
        } catch { fail(error, token: token, locationFailure: record == nil) }
    }
    public func pulse() async {
        guard phase == .active, let token = begin() else { return }
        defer { end(token) }
        do {
            try checkForeground(); guard let location else { throw RoamLiveFailure.unavailable }
            let fix: RoamDeviceFix
            do {
                samplingOperation = token; changed()
                defer { if samplingOperation == token { samplingOperation = nil; changed() } }
                let raw = try await location.currentFix(); try check(token)
                fix = try accepted(raw)
            } catch where RoamLiveSampleGate.isSampleMiss(error) {
                try check(token)
                // QA-108: one poor or late sample is not a reason to stop the walk; keep the anchor and wait.
                guard sampleGate.missed(at: monotonicNow(), window: sampleMissWindow) else { return }
                throw error
            }
            sampleGate.accepted()
            let moved = try accumulate(fix)
            // Tiles that wait for the network also go again while the player stands still.
            if moved || uploadError != nil, revealIsDue { try await revealWhileWalking(token) }
            guard moved else { return }
            if lastPlaces == nil || now().timeIntervalSince(lastPlaces!) >= 30 { try await refreshPlaces(fix, token: token) }
            if presenceEnabled, let id = record?.sessionID, lastPresence == nil || now().timeIntervalSince(lastPresence!) >= 30 {
                lastPresence = now()
                do { try await requireService().presence(sessionID: id, fix: fix, explorationPercent: explorationPercent); try check(token); presenceError = false }
                catch { try check(token); presenceError = true } // No claim of disappearance; server expiry is five minutes.
            }
        } catch { fail(error, token: token, locationFailure: true) }
    }
    public func pause() {
        capturedFinishedRoute = nil
        capturedPlaceMemory = nil
        pauseLocalElapsed()
        unstartedContinuation = nil; closedWalk = nil
        generation += 1; operation = nil; busy = false; location?.stop()
        previousFix = nil; lastFix = nil; presenceEnabled = false
        if phase != .finished && record != nil { phase = record?.pendingWrite == nil ? .paused : .recoveryRequired }
        else if phase == .acquiring { phase = .ready }
        changed()
    }
    /// OWN-D-07.d: going to the background is not a stop while the walk holds a session background hold
    /// (`mp:pages/roam/index.js` onHide keeps the clock while real location is on). Otherwise it still pauses.
    public func setForeground(_ value: Bool) {
        foreground = value
        if !value, !continuesInBackground { pause() }
    }
    /// Active walk whose location provider holds background updates.
    public var continuesInBackground: Bool { phase == .active && location?.continuesInBackground == true }
    /// ROAM-r11-5: the server confirmed a mid-session 附近的人位置分享 change; the next fix reports (or stops reporting) presence.
    public func setPresenceSharing(_ visible: Bool) {
        guard phase == .active || phase == .paused else { return }
        presenceEnabled = visible && presenceAvailable
        lastPresence = nil
        changed()
    }
    public func resume(purposeAccepted: Bool, presenceAccepted: Bool = false) async {
        guard phase == .paused, record?.finishRequested == false else { return }
        guard purposeAccepted else { error = RoamLiveFailure.consentRequired; changed(); return }
        guard record?.pendingWrite == nil else { phase = .recoveryRequired; changed(); return }
        presenceEnabled = presenceAccepted && presenceAvailable; previousFix = nil; phase = .active
        sampleGate.reset()
        resumeLocalElapsed()
        await pulse()
    }
    public func recover() async {
        guard record != nil, phase != .active, let token = begin() else { return }
        capturedPlaceMemory = nil
        localElapsed = nil // Recovery has no trustworthy accumulated-duration field.
        defer { end(token) }
        do {
            guard let record else { throw RoamLiveFailure.recoveryRequired }
            // Capture the complete bytes before the asynchronous fact read. A concurrent journal
            // change must not be overwritten by either proof creation or the eventual user action.
            let unstartedSnapshot: RoamUnstartedJournalSnapshot?
            if RoamLiveJournal.canContinueUnstarted(record) { unstartedSnapshot = try journal.captureUnstarted(record) }
            else { unstartedSnapshot = nil }
            try check(token) // Storage callbacks cannot switch the owner before the fact request.
            phase = .recovering; error = nil; changed()
            let fact = try await requireService().fact(key: record.clientSessionKey); try check(token)
            try validate(fact, record: record)
            if fact.state == .finished {
                guard fact.hasCompleteSettlement else { markClosed(record, by: fact); throw RoamExperienceFailure.incompleteSettlement }
                // The server settled this walk already: tiles that still wait here cannot join it any more.
                if !record.pendingTiles.isEmpty {
                    var settled = record
                    settled.pendingTiles = []; settled.pendingWrite = nil; try persist(settled)
                }
                try archive(fact); return
            }
            // A missing server row is not permission to erase an uncertain local write.
            // Keep its durable marker: a second lookup or a new controller must see it too.
            if fact.state == .notFound, record.sessionID == nil,
               record.pendingWrite != nil, record.pendingTiles.isEmpty, record.allTiles.isEmpty,
               record.unresolvedActions.isEmpty, record.confirmedPOIIDs.isEmpty,
               record.confirmedShops.isEmpty, record.distanceMeters == 0 {
                markClosed(record, by: fact); throw RoamLiveFailure.recoveryRequired
            }
            if fact.state == .notFound, let snapshot = unstartedSnapshot {
                guard fact.sessionID == nil,
                      fact.clientSessionKey == nil || fact.clientSessionKey == record.clientSessionKey,
                      try journal.matchesUnstarted(snapshot), let identity = boundIdentity else {
                    throw RoamLiveFailure.journalUnavailable
                }
                try check(token)
                phase = .paused
                unstartedContinuation = .init(identity: identity, generation: generation, snapshot: snapshot)
                return // Pending-free NOT_FOUND preparation does not rewrite the journal.
            }
            var draft = record
            if fact.state == .active { draft.sessionID = fact.sessionID }
            else if record.sessionID != nil { markClosed(record, by: fact); throw RoamLiveFailure.recoveryRequired }
            // A keyed reveal is idempotent; keep the actual batch for an explicit resume.
            // An ACTIVE read is proof that a prior finish did not settle at read time, never automatic retry authority.
            draft.pendingWrite = nil; try persist(draft); phase = .paused
        } catch { fail(error, token: token) }
    }
    /// A NOT_FOUND about another walk (another key or number) proves nothing about this one: its record stays.
    private func markClosed(_ record: RoamLiveRecord, by fact: RoamSessionFact) {
        if fact.state == .notFound {
            guard fact.clientSessionKey == nil || fact.clientSessionKey == record.clientSessionKey,
                  fact.sessionID == nil || fact.sessionID == record.sessionID else { return }
        }
        closedWalk = boundIdentity.map { ClosedWalk(identity: $0, generation: generation, record: record) }
    }
    /// The last check proved that the server cannot go on with this record. Without a way out no later walk could start.
    public var canPutAwayClosedWalk: Bool {
        guard let closedWalk, !busy, foreground, phase == .recoveryRequired, isAvailable,
              closedWalk.generation == generation, let current = service?.identity,
              current == closedWalk.identity, boundIdentity == closedWalk.identity,
              let record, record == closedWalk.record else { return false }
        return true
    }
    /// The player's own confirmed choice, never automatic: removes this phone's record of a walk the server cannot go on with.
    public func putAwayClosedWalk() {
        guard canPutAwayClosedWalk, let record else { closedWalk = nil; changed(); return }
        closedWalk = nil // One answer allows one removal; after a failed one the walk is checked again.
        do { try journal.clear(scope: record.scope) } catch { self.error = error; changed(); return }
        capturedPlaceMemory = nil; firstShopDiscovery = nil; localElapsed = nil
        self.record = nil; track = []; places = []; registeredShops = []; grid = []; tileSeenAt = [:]
        lastFix = nil; previousFix = nil; origin = nil; lastReveal = nil; lastPresence = nil
        placesReadError = nil; registeredShopsReadError = nil; forgetNearbyRead(); forgetUploadFailure()
        error = nil; phase = .unavailable
        prepare()
    }
    /// A NOT_FOUND reply is authority only for this exact unchanged, pending-free local intent.
    public var canContinueUnstartedRoam: Bool {
        guard let proof = unstartedContinuation else { return false }
        return acceptsUnstartedContinuation(proof)
    }
    private func acceptsUnstartedContinuation(_ proof: UnstartedContinuation) -> Bool {
        guard !busy, foreground, phase == .paused, isAvailable,
              proof.generation == generation, let current = service?.identity,
              current == proof.identity, boundIdentity == proof.identity,
              current.scope.storageKey == proof.identity.scope.storageKey,
              let record, record == proof.snapshot.record,
              record.scope.storageKey == proof.identity.scope.storageKey else { return false }
        return RoamLiveJournal.canContinueUnstarted(record)
    }
    /// Explicit user gesture changes local intent only. Resume/location remains a separate consented action.
    public func continueUnstartedRoam() {
        guard let proof = unstartedContinuation else { return }
        guard acceptsUnstartedContinuation(proof) else { unstartedContinuation = nil; changed(); return }
        unstartedContinuation = nil // Consume before any storage callback or failure; never blind-retry.
        do {
            let draft = try journal.continueUnstarted(proof.snapshot) { self.acceptsUnstartedContinuation(proof) }
            guard acceptsUnstartedContinuation(proof) else { throw RoamLiveFailure.staleIdentity }
            record = draft; error = nil; phase = .paused
        } catch {
            guard service?.identity == proof.identity, boundIdentity == proof.identity,
                  service?.identity?.scope.storageKey == proof.identity.scope.storageKey else { invalidate(); return }
            self.error = error; phase = .recoveryRequired
        }
        changed()
    }
    public func finish() async {
        capturedPlaceMemory = nil
        guard [.active, .paused].contains(phase) else { return }
        // The end was confirmed while a short read or write ran: end after it instead of dropping the player's choice.
        while busy, !awaitsSample {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled, [.active, .paused].contains(phase) else { return }
        }
        // QA-502: retire a pulse that only waits for GPS; its late sample fails `check` and changes nothing.
        if awaitsSample { operation = nil; samplingOperation = nil; busy = false }
        guard let token = begin() else { return }
        defer { end(token) }
        pauseLocalElapsed()
        location?.stop(); previousFix = nil; lastFix = nil; presenceEnabled = false
        do {
            guard var draft = record, draft.pendingWrite == nil else { throw RoamLiveFailure.recoveryRequired }
            draft.finishRequested = true; try persist(draft); phase = .finishing; error = nil; changed()
            while record?.pendingTiles.isEmpty == false { try await flushReveal(token) }
            guard let id = record?.sessionID else { throw RoamLiveFailure.recoveryRequired }
            draft = record!; draft.pendingWrite = .finish; try persist(draft)
            try await requireService().finish(sessionID: id, poiIDs: draft.confirmedPOIIDs, distanceMeters: Int(draft.distanceMeters.rounded()),
                                      track: track.map(\.coordinate))
            try check(token)
            let fact = try await requireService().fact(key: draft.clientSessionKey); try check(token)
            try validate(fact, record: draft); guard fact.state == .finished else { throw RoamLiveFailure.recoveryRequired }
            try archive(fact)
        } catch { fail(error, token: token) }
    }
    /// Read retry needs the same already accepted foreground fix. It never asks for a location.
    public var canRetryNearbyRead: Bool {
        guard nearbyReadFailed, phase == .active, foreground, !busy, isAvailable,
              let current = service?.identity, let boundIdentity, current == boundIdentity,
              current.scope.storageKey == boundIdentity.scope.storageKey,
              let record, record.scope.storageKey == boundIdentity.scope.storageKey,
              record.sessionID != nil, !record.finishRequested, record.pendingWrite == nil,
              let fix = lastFix, fix.datum == .gcj02, fix.accuracyMeters <= 80,
              (-2...30).contains(now().timeIntervalSince(fix.measuredAt)) else { return false }
        return true
    }
    public func retryNearbyRead() async {
        guard canRetryNearbyRead, let fix = lastFix, let token = begin() else { return }
        defer { end(token) }
        do {
            try checkForeground(); try check(token)
            try await refreshPlaces(fix, token: token)
        } catch {
            // Source failures are recorded by refreshPlaces. Its only escaping errors invalidate
            // this read's lifecycle; cancellation/stale ownership must not replace a global error.
            return
        }
    }
    /// Existing nearby metadata only; never a discovery or arrival receipt.
    public func merchantDescription(for place: RoamPlace) -> String? {
        guard phase == .active, foreground, !busy, isAvailable, placesReadError == nil,
              let current = service?.identity, current == boundIdentity,
              let record, record.scope.storageKey == current.scope.storageKey,
              record.sessionID != nil, !record.finishRequested, record.pendingWrite == nil,
              place.isSupported, place.type == 2,
              let row = places.first(where: { $0.id == place.id && $0 == place }),
              let text = row.merchantDescriptionText, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }
    /// No automatic proximity rewards. The user chooses each verified source POI.
    public func discover(_ place: RoamPlace) async { await visit(place, shop: false) }
    public func visitShop(_ place: RoamPlace) async { await visit(place, shop: true) }
    public func gapMeters(_ place: RoamPlace, shop: Bool) -> Int? {
        guard let current = lastFix, let point = place.coordinate else { return nil }
        let radius = shop ? 130 : Double((place.radiusM ?? 0) > 0 ? place.radiusM! : 120) + 30
        return max(0, Int(ceil(RoamExperienceMath.distanceMeters(current.coordinate, point) - radius)))
    }
    public func actionUnresolved(_ place: RoamPlace, shop: Bool) -> Bool { record?.unresolvedActions.contains(actionKey(place, shop: shop)) == true }
    public func actionConfirmed(_ place: RoamPlace, shop: Bool) -> Bool {
        shop ? record?.confirmedShops.contains(actionKey(place, shop: true)) == true : record?.confirmedPOIIDs.contains(place.id) == true
    }
    private func visit(_ place: RoamPlace, shop: Bool) async {
        guard phase == .active, place.isSupported, !shop || place.type == 2,
              places.contains(where: { $0.id == place.id && $0 == place }), !actionConfirmed(place, shop: shop), let token = begin() else { return }
        defer { end(token) }
        do {
            try checkForeground()
            guard !actionUnresolved(place, shop: shop) else { throw RoamLiveFailure.unresolvedVisit }
            guard let location, var draft = record, let id = draft.sessionID else { throw RoamLiveFailure.recoveryRequired }
            let raw = try await location.currentFix(); try check(token)
            let fix = try accepted(raw); lastFix = fix
            guard gapMeters(place, shop: shop) == 0 else { throw RoamLiveFailure.outOfRange }
            let action = actionKey(place, shop: shop)
            draft.unresolvedActions.append(action); try persist(draft) // Before dispatch, even if canceled or killed.
            var receivedMeaning: String?
            if shop {
                let receipt = try await requireService().shopVisit(sessionID: id, sourceType: 1, sourceID: place.id, fix: fix)
                try check(token); guard receipt.recorded else { throw RoamLiveFailure.unresolvedVisit }
                draft.confirmedShops.append(action)
                // ROAM-r11-7: a shop found for the first time raises the 首次发现 card (MP pages/roam/index.js:4643-4652).
                if place.found != true { firstShopDiscovery = place }
            } else {
                let receipt = try await requireService().discover(sessionID: id, poiID: place.id, fix: fix)
                try check(token); guard receipt.poiId == place.id else { throw APIError.malformedResponse }
                receivedMeaning = receipt.meaning
                draft.confirmedPOIIDs.append(place.id)
            }
            draft.unresolvedActions.removeAll { $0 == action }; try persist(draft); error = nil
            if !shop, operation == token, !Task.isCancelled, phase == .active, foreground, isAvailable,
               let identity = boundIdentity, service?.identity == identity,
               record?.scope.storageKey == identity.scope.storageKey,
               record?.clientSessionKey == draft.clientSessionKey, record?.sessionID == id,
               record?.confirmedPOIIDs.contains(place.id) == true,
               record?.unresolvedActions.contains(action) == false {
                capturedPlaceMemory = nil
                if let text = receivedMeaning, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    capturedPlaceMemory = .init(identity: identity, clientSessionKey: draft.clientSessionKey,
                        sessionID: id, value: .init(poiID: place.id, placeName: place.name, text: text))
                }
            }
        } catch {
            guard operation == token else { return }
            self.error = error // Keep uncertain target locked; only final server settlement can reconcile aggregate rewards.
        }
    }
    public func registeredShopGap(_ shop: RoamRouteNode) -> Int? {
        guard let current = lastFix, let coordinate = shop.coordinate else { return nil }
        return max(0, Int(ceil(RoamExperienceMath.distanceMeters(current.coordinate, coordinate) - 130)))
    }
    public func registeredShopConfirmed(_ shop: RoamRouteNode) -> Bool { record?.confirmedShops.contains("shop:2:\(shop.id)") == true }
    public func registeredShopUnresolved(_ shop: RoamRouteNode) -> Bool { record?.unresolvedActions.contains("shop:2:\(shop.id)") == true }
    public func visitRegisteredShop(_ shop: RoamRouteNode) async {
        guard phase == .active, registeredShops.contains(shop), !registeredShopConfirmed(shop), let token = begin() else { return }
        defer { end(token) }
        do {
            try checkForeground()
            guard !registeredShopUnresolved(shop) else { throw RoamLiveFailure.unresolvedVisit }
            guard let location, var draft = record, let id = draft.sessionID else { throw RoamLiveFailure.recoveryRequired }
            let raw = try await location.currentFix(); try check(token)
            let fix = try accepted(raw); lastFix = fix
            guard registeredShopGap(shop) == 0 else { throw RoamLiveFailure.outOfRange }
            let action = "shop:2:\(shop.id)"
            draft.unresolvedActions.append(action); try persist(draft)
            let receipt = try await requireService().shopVisit(sessionID: id, sourceType: 2, sourceID: shop.id, fix: fix)
            try check(token); guard receipt.recorded else { throw RoamLiveFailure.unresolvedVisit }
            draft.confirmedShops.append(action); draft.unresolvedActions.removeAll { $0 == action }; try persist(draft); error = nil
        } catch { guard operation == token else { return }; self.error = error }
    }
    private func actionKey(_ place: RoamPlace, shop: Bool) -> String { "\(shop ? "shop:1" : "poi"):\(place.id)" }
    /// QA-108: the first sample after the location hold starts is often the cached one (older than 30 s); the start
    /// reads a few more samples within `RoamLiveSampleGate.startAttempts` before calling the location unusable.
    private func firstAcceptedFix(_ location: any RoamDeviceLocationProviding, token: UUID) async throws -> RoamDeviceFix {
        var attempt = 0
        while true {
            attempt += 1
            do {
                let raw = try await location.currentFix(); try check(token)
                return try accepted(raw)
            } catch where RoamLiveSampleGate.isSampleMiss(error) && attempt < RoamLiveSampleGate.startAttempts {
                try check(token)
            }
        }
    }
    private func accepted(_ raw: RoamDeviceFix) throws -> RoamDeviceFix {
        guard raw.accuracyMeters <= 80, (-2...30).contains(now().timeIntervalSince(raw.measuredAt)) else { throw RoamLiveFailure.locationQuality }
        return try RuntimeLocationProjection.gcj02(raw, now: now())
    }
    private func accumulate(_ fix: RoamDeviceFix) throws -> Bool {
        guard var draft = record, let tile = RoamExperienceMath.tileKey(fix.coordinate), draft.allTiles.count < 10_000 else { throw RoamLiveFailure.capacityReached }
        if let previous = previousFix {
            // An out-of-order or repeated sample is skipped, never a reason to pause (QA-108).
            if fix.measuredAt <= previous.measuredAt { return false }
            let distance = RoamExperienceMath.distanceMeters(previous.coordinate, fix.coordinate)
            if distance < 3 { lastFix = fix; return false }
            if distance > 120 { previousFix = fix; lastFix = nil; return false } // Reset anchor; do not turn a GPS jump into distance/reveals.
            draft.distanceMeters += distance
        }
        previousFix = fix; lastFix = fix
        if origin == nil { origin = fix.coordinate }
        if !draft.allTiles.contains(tile) {
            draft.allTiles.append(tile); draft.pendingTiles.append(tile)
            let millis = Int64((fix.measuredAt.timeIntervalSince1970 * 1000).rounded())
            if millis > 0 { tileSeenAt[tile] = millis }
        }
        try persist(draft)
        track.append(RoamHistoryPoint(coordinate: fix.coordinate))
        // MP 72d72eb7 (L05-068, roam-track-simplify.js `limitTrack`): past 180 points the live track is simplified
        // (both ends kept, largest deviations first, 8 m epsilon), never by dropping the oldest point. The newest
        // fix is the tail, so it stays. Distance lives on `record.distanceMeters`, not on the track.
        if track.count > RoamLiveTrackBudget.maxPoints { track = RoamLiveTrackBudget.limit(track) }
        updateGrid(fix.coordinate)
        return true
    }
    private func updateGrid(_ point: RoamCoordinate) {
        guard let origin else { return }
        let x = (point.longitude - origin.longitude) * 111_320 * cos(origin.latitude * .pi / 180)
        let y = (point.latitude - origin.latitude) * 111_320
        // Retain the mini's bounded 20×20 local exploration grid; never derive a percent from lifetime tile count.
        guard abs(x) <= 700, abs(y) <= 700 else { return }
        for gx in Int(floor((x - 55) / 60))...Int(floor((x + 55) / 60)) {
            for gy in Int(floor((y - 55) / 60))...Int(floor((y + 55) / 60)) where abs(gx * 60) <= 600 && abs(gy * 60) <= 600 { grid.insert("\(gx),\(gy)") }
        }
    }
    private var revealIsDue: Bool {
        if let revealFailedAt { return now().timeIntervalSince(revealFailedAt) >= 10 }
        guard let lastReveal else { return true }
        return now().timeIntervalSince(lastReveal) >= 10 || (record?.pendingTiles.count ?? 0) >= 50
    }
    /// A lost connection or a busy server does not end the walk. The keyed reveal is idempotent, so its batch stays in
    /// `pendingTiles` and is sent again; a refusal, a lost account or an unsaved journal still stops the walk.
    private func revealWhileWalking(_ token: UUID) async throws {
        do { try await flushReveal(token) }
        catch where Self.isUploadRetryable(error) {
            try check(token)
            guard var draft = record, draft.sessionID != nil, draft.pendingWrite == .reveal else { throw error }
            draft.pendingWrite = nil; try persist(draft)
            revealFailedAt = now(); uploadError = error
        }
    }
    private static func isUploadRetryable(_ error: Error) -> Bool {
        if case .httpStatus(let status)? = error as? APIError { return status == 408 || status == 429 || (500...599).contains(status) }
        return HTTPRequestRetrySupport.isTransientTransportError(error)
    }
    private func forgetUploadFailure() { revealFailedAt = nil; uploadError = nil }
    private func flushReveal(_ token: UUID) async throws {
        guard var draft = record, !draft.pendingTiles.isEmpty else { return }
        guard draft.pendingWrite == nil else { throw RoamLiveFailure.recoveryRequired }
        let batch = Array(draft.pendingTiles.prefix(200))
        draft.pendingWrite = .reveal; try persist(draft)
        let receipt = try await requireService().reveal(sessionID: draft.sessionID, clientSessionKey: draft.clientSessionKey, tiles: batch)
        try check(token)
        guard draft.sessionID == nil || receipt.sessionId == draft.sessionID else { throw APIError.malformedResponse }
        draft.sessionID = receipt.sessionId; draft.pendingTiles.removeFirst(batch.count); draft.pendingWrite = nil
        try persist(draft); lastReveal = now(); forgetUploadFailure()
    }
    private func refreshPlaces(_ fix: RoamDeviceFix, token: UUID) async throws {
        do { let values = try await requireService().places(fix: fix); try check(token); places = values; lastPlaces = now(); placesReadError = nil; placesWereRead = true }
        catch { try check(token); placesReadError = error } // This source owns only its own read failure, never a visit/location/finish error.
        do { let values = try await requireService().registeredShops(fix: fix); try check(token); registeredShops = values; registeredShopsReadError = nil; registeredShopsWereRead = true }
        catch { try check(token); registeredShopsReadError = error }
    }
    private func validate(_ fact: RoamSessionFact, record: RoamLiveRecord) throws {
        guard RoamRecoveryQuery.clientSessionKey(record.clientSessionKey).matches(fact),
              record.sessionID == nil || fact.state == .notFound || fact.sessionID == record.sessionID else { throw APIError.malformedResponse }
    }
    private func archive(_ fact: RoamSessionFact) throws {
        guard let record, fact.hasCompleteSettlement, record.pendingTiles.isEmpty, let id = fact.sessionID else { throw RoamExperienceFailure.incompleteSettlement }
        let routeIdentity = boundIdentity, routeGeneration = generation, routeOperation = operation
        let routePoints = track
        let sessionRecords = record.allTiles.compactMap { tile -> RoamSettledTileRecord? in
            guard let at = tileSeenAt[tile], at > 0 else { return nil }
            return RoamSettledTileRecord(tile: tile, collectedAt: at)
        }
        settlement = fact
        guard let history, history.scope == record.scope else { throw RoamLiveFailure.journalUnavailable }
        var fields: [String: Any] = ["ts": Int64(record.startedAt.timeIntervalSince1970 * 1000), "serverSessionID": id,
            "distance": record.distanceMeters / 1000, "shops": fact.result!.sessionShops!, "track": [], "pois": [], "photos": []]
        if let medal = fact.result?.medal { fields["medal"] = medal }
        if let name = fact.result?.shopMedal?.name { fields["shopMedalName"] = name }
        // QA-260: the record reads the same settled counts the finish recap shows.
        if let tiles = fact.result?.newTiles { fields["newTiles"] = tiles }
        if let pois = fact.result?.newPois { fields["newPois"] = pois }
        var archived = try JSONDecoder().decode(RoamHistoryRecord.self, from: JSONSerialization.data(withJSONObject: fields))
        // The same points `finish` sends (`track`, read back by `api/roam/passport/record`), so the record keeps its route
        // on this phone too. A route that cannot be stored never holds the settlement back.
        var routed: RoamHistoryRecord?
        if track.count > 1 {
            fields["track"] = track.map { ["lat": $0.lat, "lng": $0.lng] }
            routed = try? JSONDecoder().decode(RoamHistoryRecord.self, from: JSONSerialization.data(withJSONObject: fields))
        }
        if let routed, (try? history.prependSettled(routed, fact: fact)) != nil { archived = routed }
        else { try history.prependSettled(archived, fact: fact) }
        try journal.clear(scope: record.scope)
        completedHistory = .init(timestamp: archived.ts, serverSessionID: id)
        forgetUploadFailure()
        self.record = nil; phase = .finished; error = nil; lastFix = nil; previousFix = nil; track = []; places = []; registeredShops = []; grid = []; presenceEnabled = false
        // Publishing this optional memory never changes settlement or persistence success.
        if let identity = routeIdentity, routeOperation != nil, operation == routeOperation,
           generation == routeGeneration, boundIdentity == identity, service?.identity == identity,
           isAvailable, foreground, fact.clientSessionKey == record.clientSessionKey,
           let reference = completedHistory {
            capturedFinishedRoute = .init(identity: identity, clientSessionKey: record.clientSessionKey,
                reference: reference, points: routePoints, sessionRecords: sessionRecords)
            tileSeenAt = [:]
        }
    }
    private func persist(_ draft: RoamLiveRecord) throws { try journal.write(draft); record = draft }
    private func checkForeground() throws { guard foreground || continuesInBackground else { throw RoamLiveFailure.foregroundRequired } }
    private func begin() -> UUID? {
        guard !busy else { return nil }
        unstartedContinuation = nil; closedWalk = nil
        guard isAvailable, let identity = service?.identity, identity == boundIdentity else { invalidate(); phase = .unavailable; changed(); return nil }
        let token = UUID(); operation = token; busy = true; changed(); return token
    }
    private func check(_ token: UUID) throws {
        try Task.checkCancellation()
        guard operation == token, boundIdentity != nil, service?.identity == boundIdentity, isAvailable else { throw RoamLiveFailure.staleIdentity }
    }
    private func end(_ token: UUID) { if operation == token { operation = nil; busy = false; changed() } }
    private func fail(_ error: Error, token: UUID, locationFailure: Bool = false) {
        guard operation == token else { return }
        guard service?.identity == boundIdentity, isAvailable else { invalidate(); return }
        capturedPlaceMemory = nil
        pauseLocalElapsed()
        location?.stop(); previousFix = nil; lastFix = nil; presenceEnabled = false; self.error = error
        phase = record?.pendingWrite != nil ? .recoveryRequired : (record == nil ? (locationFailure ? .locationDenied : .unavailable) : .paused)
        if phase == .paused, record?.finishRequested == true || closedWalk != nil { phase = .recoveryRequired }
    }
    public func invalidate() {
        capturedFinishedRoute = nil
        capturedPlaceMemory = nil
        localElapsed = nil
        unstartedContinuation = nil; closedWalk = nil
        placesReadError = nil; registeredShopsReadError = nil
        completedHistory = nil
        generation += 1; operation = nil; busy = false; location?.stop(); record = nil; settlement = nil; places = []; registeredShops = []; track = []
        tileSeenAt = [:]; forgetNearbyRead(); forgetUploadFailure()
        lastFix = nil; previousFix = nil; origin = nil; grid = []; boundIdentity = nil; presenceEnabled = false; error = nil; phase = .unavailable; changed()
    }
    private func changed() { onChange?(); publishLiveActivity() }
    private func publishLiveActivity() {
        guard let liveActivity else { return }
        let places = record.map { Set($0.confirmedPOIIDs).count + Set($0.confirmedShops).count }
        let update = QuestLiveActivityMapping.roam(phase: phase, hasRecord: record != nil, distanceMeters: record?.distanceMeters,
            placesRevealed: places, elapsedSeconds: record == nil ? nil : localForegroundElapsedSeconds, now: now(), previous: liveActivityContent)
        switch update {
        case .show(_, let content): liveActivityContent = content
        case .end: liveActivityContent = nil
        }
        liveActivity.publish(update)
    }
}

/// In-memory only. A bad clock sample permanently makes this measurement unknown.
struct RoamForegroundElapsedClock {
    private var accumulated: TimeInterval = 0
    private var anchor: TimeInterval?
    private var latest: TimeInterval
    private var valid = true
    init?(now: TimeInterval) {
        guard now.isFinite, now >= 0 else { return nil }
        anchor = now; latest = now
    }
    private mutating func value(at now: TimeInterval) -> TimeInterval? {
        guard valid, now.isFinite, now >= 0, now >= latest else { valid = false; return nil }
        latest = now
        let value = accumulated + (anchor.map { now - $0 } ?? 0)
        guard value.isFinite, value >= 0, value < Double(Int.max) else { valid = false; return nil }
        return value
    }
    mutating func seconds(at now: TimeInterval) -> Int? {
        value(at: now).map { Int($0.rounded(.down)) }
    }
    mutating func pause(at now: TimeInterval) {
        guard let value = value(at: now) else { return }
        accumulated = value; anchor = nil
    }
    mutating func resume(at now: TimeInterval) {
        guard value(at: now) != nil, anchor == nil else { return }
        anchor = now
    }
}

/// A server-provided description, not an award receipt or a persisted history field.
public struct RoamLivePlaceMemory: Equatable, Identifiable {
    public let id = UUID()
    public let poiID: Int
    public let placeName: String
    public let text: String
}

/// MP `utils/roam-track-simplify.js` `limitTrack` (`DEFAULT_MAX_POINTS` 180, `DEFAULT_EPSILON_METERS` 8), sharing the
/// `TeamWalkedTrail.simplify` port of `simplifyTrack`.
public enum RoamLiveTrackBudget {
    public static let maxPoints = 180
    public static let epsilonMeters = 8.0

    public static func limit(_ track: [RoamHistoryPoint]) -> [RoamHistoryPoint] {
        guard track.count > maxPoints else { return track }
        let points = track.map { TeamTrailPoint(latitude: $0.lat, longitude: $0.lng) }
        let kept = TeamWalkedTrail.simplify(points, maxPoints: maxPoints, epsilonMeters: epsilonMeters)
        return kept.compactMap { point in
            RoamCoordinate(latitude: point.latitude, longitude: point.longitude).map(RoamHistoryPoint.init(coordinate:))
        }
    }
}

/// QA-108: when a live walk stops by itself. A single missed sample (accuracy over 80 m, a cached or late fix, the
/// provider's 30 s timeout) is skipped; only a window with no accepted fix pauses the walk. A revoked hold
/// (`PlayExperienceError.disabled`), cancellation or an identity change are not sample misses and still stop at once.
public struct RoamLiveSampleGate: Equatable, Sendable {
    /// Seconds without an accepted fix before the walk pauses.
    public static let defaultWindow: TimeInterval = 60
    /// Samples the start reads before it reports the location as unusable.
    public static let startAttempts = 3
    public private(set) var firstMissAt: TimeInterval?
    public init() {}

    public static func isSampleMiss(_ error: Error) -> Bool {
        if let failure = error as? RoamLiveFailure { return failure == .locationQuality }
        if let failure = error as? APIError { return failure == .invalidRequest } // projection: poor or stale fix
        if let failure = error as? PlayExperienceError { return failure == .unsupported } // provider timeout
        return false
    }

    public mutating func accepted() { firstMissAt = nil }
    public mutating func reset() { firstMissAt = nil }

    /// Records a missed sample at monotonic `now`; true when the miss window is used up and the walk should pause.
    public mutating func missed(at now: TimeInterval, window: TimeInterval = defaultWindow) -> Bool {
        guard now.isFinite else { return true }
        guard let first = firstMissAt, now >= first else { firstMissAt = now; return window <= 0 }
        return now - first >= window
    }
}
