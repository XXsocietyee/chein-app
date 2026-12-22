import Combine
import Foundation
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// r17 lane C behind the L19 run page: progress clocks and festival lines, device speed, 遇到问题, and the usage events
/// only this layer can time. The page is `CheinUI/Sources/L19Games/L19RunLayer.swift`.
extension L19GamesLive {
    // MARK: Clocks and festival (r17-L16)

    func l19Extras(scope: L19PlayScope) async -> L19PlayExtras? {
        // 1.0: festival overlay and progress clocks are not served (CheinUnservedFeature.playExtras), as in PlayRetentionLayer.
        guard CheinUnservedFeature.playExtras.isShown, let session, let runtime = session.playExperience(for: Self.core(scope)),
              let topicID = runtime.snapshot?.result.topicID, topicID > 0 else { return nil }
        var activityID: Int?
        if case .activity(let id) = scope { activityID = id }
        let client = CityRetentionBridge.client(for: session)
        let clocks = try? await client.progressClocks(topicID: topicID, activityID: activityID)
        let overlay = try? await client.overlay(topicID: topicID)
        if clocks == nil, overlay == nil { return nil }
        return L19PlayExtras(
            clocks: (clocks ?? []).map { L19PlayClock(id: $0.key, label: $0.label, value: $0.value, segments: $0.segments) },
            festival: overlay.flatMap(Self.festival)
        )
    }

    static func festival(_ overlay: FestivalOverlay) -> L19Festival? {
        guard overlay.active != nil else { return nil }
        return L19Festival(enter: overlay.lines(for: .enter), checkin: overlay.lines(for: .checkinSuccess), finish: overlay.lines(for: .finish))
    }

    // MARK: Speed (r17-L16 heads-up)

    /// The shared session tracker's fixes, foreground only, while the page listens. `start()` reads only with location
    /// access already given and the usage agreement accepted; it never asks. Nothing is stored or sent.
    func l19Speeds() -> AsyncStream<Double>? {
        guard CityOrientationLocationObserver.currentAccess == .granted else { return nil }
        return AsyncStream { continuation in
            let reading = Task { @MainActor in
                let observer = CityOrientationLocationObserver()
                observer.start()
                if observer.isHeld {
                    for await speed in observer.$speed.values {
                        if let speed { continuation.yield(speed) }
                    }
                }
                observer.stop()
                continuation.finish()
            }
            continuation.onTermination = { _ in reading.cancel() }
        }
    }

    // MARK: 遇到问题 (r17-L22)

    func l19CanReportIssue(scope: L19PlayScope) -> Bool {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)), runtime.snapshot != nil,
              let source = runFeedbackSource() else { return false }
        return source.sendsRunFeedback
    }

    /// The choice goes to `POST api/play/feedback/submit` for this run, in the mini program's words. A run that has no id
    /// yet (nothing arrived) has only the usage event.
    func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)),
              let picked = PlayReportChoice(rawValue: choice.rawValue) else { return .failed("") }
        let context = Self.feedbackContext(runtime, scope: scope, stationID: stationID)
        guard let runID = context.runID, let draft = PlayFeedbackLoop.feedbackDraft(context, choice: picked, note: "") else {
            return Self.reportWithoutRun(context, choice: picked) { session.recordUsage($0) }
        }
        guard let source = runFeedbackSource(), let token = session.token, AuthRequestBuilder.isValidToken(token) else { return .failed("") }
        if let earlier = pendingFeedback[runID] {
            // The last answer was lost: settle that one under its own id before anything new is sent.
            guard let envelope = try? await source.rereadRunFeedback(earlier, token: token) else { return .unconfirmed }
            let outcome = settle(envelope, runID: runID)
            if outcome == .unconfirmed || earlier == draft { return outcome }
        }
        if let event = PlayFeedbackLoop.issueEvent(context, choice: picked) { session.recordUsage(.playFeedback(event)) }
        pendingFeedback[runID] = draft
        do {
            let envelope = try await SessionOfflineSyncModel.shared.performWriteOptIn(session: session, routes: ["/api/play/feedback/submit"]) {
                try await source.runFeedback(draft, token: token)
            }
            return settle(envelope, runID: runID)
        } catch {
            pendingFeedback[runID] = nil
            return .failed("")
        }
    }

    /// No run id yet (nothing arrived): the usage event is the whole report, so it counts only when it was queued.
    /// A held value (STUCK on an older server), no consent or a full queue is a failure, never a false 已收到.
    static func reportWithoutRun(_ context: PlayFeedbackContext, choice: PlayReportChoice,
                                 record: (UsageMoment) -> Bool) -> L19IssueOutcome {
        guard let event = PlayFeedbackLoop.issueEvent(context, choice: choice), record(.playFeedback(event)) else { return .failed("") }
        return .received
    }

    private func settle(_ envelope: JourneyEnvelope, runID: String) -> L19IssueOutcome {
        switch PostGameFeedbackOutcome.classify(envelope) {
        case .received:
            pendingFeedback[runID] = nil
            return .received
        case .unconfirmed:
            return .unconfirmed
        case .refused(_, let message):
            pendingFeedback[runID] = nil
            return .failed(PlayerSafeMessage.display(message) ?? "")
        }
    }

    private func runFeedbackSource() -> JourneyLoopSource? {
        if let feedbackSource { return feedbackSource }
        feedbackSource = session?.composition.playerJourneySource()
        return feedbackSource
    }

    static func feedbackContext(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope, stationID: Int?) -> PlayFeedbackContext {
        let snapshot = runtime.snapshot
        var scoped: Int?
        if case .topic(let id) = scope { scoped = id }
        let node = stationID.flatMap { id in snapshot?.visibleNodes.first { $0.id == id } }
        let run = snapshot?.route?.sessionID ?? snapshot?.result.routeState?.sessionID
        return PlayFeedbackContext(topicID: (snapshot?.result.topicID ?? scoped).map(String.init), chapterID: node?.chapterID.map(String.init),
                                   nodeID: node.map { String($0.id) }, runID: run.map(String.init))
    }

    // MARK: Usage events only this layer can time (r17-L22)

    func l19Note(_ note: L19PlayNote, scope: L19PlayScope) {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)) else { return }
        let context = Self.feedbackContext(runtime, scope: scope, stationID: nil)
        switch note {
        case .hidden(let milliseconds):
            session.recordUsage(.playFeedback(PlayFeedbackLoop.playHide(context, msOnScreen: milliseconds)))
        case .left:
            if let event = PlayFeedbackLoop.leave(context) { session.recordUsage(.playFeedback(event)) }
        }
    }

    func noteReadFailure(_ scope: L19PlayScope) {
        var topic: String?
        if case .topic(let id) = scope { topic = String(id) }
        session?.recordUsage(.playFeedback(PlayFeedbackLoop.clientError(PlayFeedbackContext(topicID: topic), kind: "net_fail")))
    }

    /// `verdict_wait` at 30 s and 120 s while one submission is out; nothing when it settles sooner.
    func watchingVerdict(_ kind: String, runtime: PlayExperienceCoordinator, stationID: Int, _ send: () async -> Void) async {
        var scope = L19PlayScope.topic(0)
        switch runtime.scope {
        case .activity(let id): scope = .activity(id)
        case .topic(let id): scope = .topic(id)
        }
        let context = Self.feedbackContext(runtime, scope: scope, stationID: stationID)
        let attempt = PlayFeedbackLoop.occurrence()
        let watch = Task { [weak session = self.session] in
            var waited = 0
            for mark in PlayFeedbackLoop.verdictWaitMs {
                try await Task.sleep(nanoseconds: UInt64(mark - waited) * 1_000_000)
                waited = mark
                session?.recordUsage(.playFeedback(PlayFeedbackLoop.verdictWait(context, kind: kind, waitedMs: mark, attempt: attempt)))
            }
        }
        await send()
        watch.cancel()
    }

    // MARK: Offline text copy (r17-L21) and on-site codes (r17-L17)

    /// The kept text of a route that has no route copy: reached stops with their story, the rest by name. Read-only.
    static func read(_ archive: FreeExplorationStoryArchive, scope: L19PlayScope) -> L19PlayRead {
        let reached = archive.places.map { place in
            L19PlayStation(id: place.id, name: trimmed(place.name) ?? "", address: trimmed(place.address) ?? "",
                           story: place.paragraphs.joined(separator: "\n\n"), passed: "", done: true, locked: false, lockReason: nil)
        }
        let locked = archive.lockedPlaces.map { place in
            L19PlayStation(id: place.id, name: trimmed(place.name) ?? "", address: "", story: "", passed: "", done: false, locked: true, lockReason: nil)
        }
        var activityID: Int?
        if case .activity(let id) = scope { activityID = id }
        return L19PlayRead(scope: scope, title: trimmed(archive.topicName) ?? "", summary: "", mode: .unknown, availability: .active,
                           stations: reached + locked, doneCount: reached.count, activityID: activityID, offline: true)
    }

    /// Only shop stops carry a code. True while the server does not say (an older backend keeps today's page).
    static func hasStationCodes(_ snapshot: PlaySnapshot) -> Bool {
        let nodes = snapshot.visibleNodes
        guard nodes.contains(where: \.merchantKnown) else { return true }
        return nodes.contains { ($0.merchantID ?? 0) > 0 || $0.needScan == true || PlayNodeTask.resolve(mode: snapshot.result.mode, node: $0) == .scan }
    }
}
