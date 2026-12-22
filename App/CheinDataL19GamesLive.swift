import Combine
import Foundation
import SwiftUI
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live data for lane L19 (CheinUI `L19GamesData`), L11: the shipped play-session runs on the server-authoritative
/// runtime the old `PlayExperienceView` used. `session.playExperience(for:)` owns the account-scoped recovery file,
/// the journaled arrive / answer / checkin commands and the original-receipt readback; `PlayArrivalService` takes the
/// one-shot fix. The page only shows what the receipt and the next read say. Without the coordinator (no reviewed
/// read approval) the old read-only `PlaySessionReader` path is used and nothing can be submitted.
@MainActor final class L19GamesLive: L19GamesData {
    private(set) weak var session: AppSession?
    private var arrivals: [ObjectIdentifier: PlayArrivalService] = [:]
    /// r17 L15: one team coordinator per account and activity, shared by the 队伍 button and the station pages.
    private var teams: [String: TeamSocialCoordinator] = [:]
    /// r17 lane C (`CheinDataL19RunLayerLive.swift`): one feedback source per session keeps its request ids, and the
    /// draft whose answer is unknown is checked again under the same id.
    var feedbackSource: JourneyLoopSource?
    var pendingFeedback: [String: PostGameFeedbackDraft] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var l19SignedIn: Bool { session?.isSignedIn ?? false }

    /// O5: in memory only; a change drops the open run (L19Session.accountSwitched). Never logged or sent.
    var l19AccountKey: String? {
        guard let session, session.isSignedIn, let account = session.account else { return nil }
        return "\(account.id):\(account.effectiveRole)"
    }

    /// O5: only the player's tap gets here, and only when the runtime verified the readback
    /// (`canRetryExactBranch`): the same journaled action id is sent again, never a new one.
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)) else { return .unavailable(.notOpen) }
        guard runtime.canRetryExactBranch else { return .pending(Self.read(runtime, scope: scope)) }
        await runtime.retryExactBranchAfterReadback()
        if let failed = Self.failure(runtime, stationID: runtime.submitRecovery?.nodeID ?? 0) {
            return .rejected(.server(failed), read: Self.read(runtime, scope: scope))
        }
        if runtime.unresolved || runtime.showsLastGoodRead || runtime.offlineCached { return .pending(Self.read(runtime, scope: scope)) }
        return Self.read(runtime, scope: scope).map(L19CommandOutcome.confirmed) ?? .pending(nil)
    }

    /// O5: pause a running city-orientation clock (durable pause record); the completion journal stays as it is.
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)) else { return true }
        guard runtime.canManageRun, runtime.clock.phase == .running else { return true }
        await runtime.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Int64(Date().timeIntervalSince1970 * 1000))
        return !runtime.remoteRunSaveFailed
    }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        guard let session, scope.id > 0 else { return .empty }
        // r17 R3B: a lone player's team poll stopped; every play read (a stop opened or closed) asks once more.
        if let team = team(for: scope), team.alone { Task { await team.refresh() } }
        let core = Self.core(scope)
        if let runtime = session.playExperience(for: core) {
            await runtime.load()
            if let snapshot = runtime.snapshot {
                return .loaded(Self.read(snapshot, scope: scope, runtime: runtime))
            }
            // r17-L21: no route copy (a branch route, or one too large), but its opened text was kept.
            if let archive = runtime.storyArchive, runtime.storyArchiveSource == .offline, !archive.isEmpty {
                return .loaded(Self.read(archive, scope: scope))
            }
        }
        let reader: PlaySessionReader = session.playReader(for: core)
        do {
            let snapshot: PlaySnapshot = try await reader.playSession()
            return .loaded(Self.read(snapshot, scope: scope, runtime: nil))
        } catch is CancellationError {
            return .failed(message: "")
        } catch let error as APIError {
            switch error {
            case .notConfigured, .invalidConfiguration, .invalidRequest, .unauthorized, .businessCode:
                // Not openable for this account or build; a retry would not change it.
                return .empty
            case .httpStatus(let code):
                return code >= 500 ? .failed(message: "") : .empty
            default:
                noteReadFailure(scope)
                return .failed(message: "")
            }
        } catch {
            noteReadFailure(scope)
            return .failed(message: "")
        }
    }

    // MARK: Commands

    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
        guard let runtime = await ready(scope) else { return .unavailable(.notOpen) }
        if let held = held(runtime, scope: scope) { return held }
        let arrival = arrivalService(for: runtime)
        guard arrival.offer(for: stationID) != nil else { return .unavailable(.scanRequired) }
        let context = runtime.interactionContext
        await watchingVerdict("arrive", runtime: runtime, stationID: stationID) {
            await arrival.arrive(nodeID: stationID, context: context)
        }
        let read = Self.read(runtime, scope: scope)
        switch arrival.phase {
        case .succeeded:
            return read.map(L19CommandOutcome.confirmed) ?? .pending(nil)
        case .rejected(let rejection):
            return .rejected(Self.refusal(rejection), read: read)
        case .unknown:
            return .pending(read)
        case .locationUnavailable:
            return .unavailable(.locationOff)
        case .idle where runtime.unresolved:
            return .pending(read)
        case .unavailable where runtime.offlineCached:
            // `ready` was online, so the arrival went out; only its readback fell back to the kept offline copy.
            return .pending(read)
        default:
            return .unavailable(.notOpen)
        }
    }

    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome {
        let fix = await answerFix()
        return await submit(scope: scope, stationID: stationID, evidence: .answer(answer, fix: fix))
    }

    /// QA-091: like the mini-program, an answer carries the current fix when there is one; without it the server
    /// refuses an answer that would start the run (开局前请先开启定位). No fix (denied, unavailable) sends none.
    private func answerFix() async -> PlayAnswerFix? {
        guard let fix = try? await RoamDeviceFixGCJ.currentGCJ02Fix(provider: RuntimeNativeLocationProvider(enabled: true)) else { return nil }
        return PlayAnswerFix(longitude: fix.coordinate.longitude, latitude: fix.coordinate.latitude, accuracyMeters: fix.accuracyMeters)
    }

    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome {
        await submit(scope: scope, stationID: stationID, evidence: .scan(code))
    }

    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? {
        AnyView(NativeQRScanner(onScan: onCode))
    }

    func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let session, stationID > 0, session.playExperience(for: Self.core(scope)) != nil else { return nil }
        // r17 L15: the accusation kits on this page read the team for 全队投票 and the team's pick.
        return AnyView(PlayLiveStationPage(session: session, scope: Self.core(scope), nodeID: stationID)
            .environment(\.teamSocial, team(for: scope)))
    }

    func l19TeamEntry(scope: L19PlayScope) -> AnyView? {
        team(for: scope).map { AnyView(TeamSocialL19Entry(model: $0)) }
    }

    /// Only an activity run can have a team, and only where the shipped composition built the player grant.
    private func team(for scope: L19PlayScope) -> TeamSocialCoordinator? {
        guard case .activity(let id) = scope, id > 0, let session, let account = l19AccountKey,
              let service = session.playerGapService else { return nil }
        let key = "\(account)|\(id)"
        if let team = teams[key] { return team }
        let team = TeamSocialCoordinator(service: service, activityID: id)
        teams[key] = team
        return team
    }

    // MARK: r17 L06 first arrival

    private func located(_ scope: L19PlayScope, _ stationID: Int) -> PlayNode? {
        session?.playExperience(for: Self.core(scope))?.snapshot?.visibleNodes.first { $0.id == stationID }
            .flatMap { PlayFirstArrival.hasCoordinates($0) ? $0 : nil }
    }

    /// The run map's own location session: listed on the privacy page, foreground here, never asks for permission.
    func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double> {
        guard let node = located(scope, stationID), let latitude = node.latitude, let longitude = node.longitude else {
            return AsyncStream { $0.finish() }
        }
        let observer = CityOrientationLocationObserver()
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let watch = observer.$fix.sink { fix in
                guard let fix else { return }
                continuation.yield(PlayArrivalPolicy.distanceMeters(latitude: fix.latitude, longitude: fix.longitude,
                                                                    toLatitude: latitude, toLongitude: longitude))
            }
            continuation.onTermination = { _ in
                Task { @MainActor in watch.cancel(); observer.stop() }
            }
            observer.start()
        }
    }

    func l19Directions(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let session, let node = located(scope, stationID), let make = session.platformConsumers.mapsFactory else { return nil }
        return AnyView(PlatformExternalMapHost(destination: .init(name: PlayFirstArrival.stopName(node.name), address: node.address,
                                                                  latitude: node.latitude, longitude: node.longitude),
                                               scope: session.platformConsumers.scope, makeModel: make))
    }

    func l19HintPage(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let session, stationID > 0, session.playExperience(for: Self.core(scope)) != nil else { return nil }
        return AnyView(PlayLiveStationPage(session: session, scope: Self.core(scope), nodeID: stationID, opensHelp: true))
    }

    func l19WalkLines(scope: L19PlayScope) -> AnyView? {
        guard let session else { return nil }
        return AnyView(PlayLiveWalkLines(session: session, scope: Self.core(scope)))
    }

    func l19ArrivalLine(scope: L19PlayScope, stationID: Int) async -> L19SpokenLine? {
        guard stationID > 0, let runtime = session?.playExperience(for: Self.core(scope)) else { return nil }
        return await runtime.characterLine(concept: "ARRIVE", nodeID: stationID).map(Self.spoken)
    }

    func l19FinaleLine(scope: L19PlayScope) async -> L19SpokenLine? {
        await session?.playExperience(for: Self.core(scope))?.finaleLine().map(Self.spoken)
    }

    nonisolated private static func spoken(_ line: ReactiveLine) -> L19SpokenLine {
        L19SpokenLine(speaker: line.speaker ?? "", text: line.text)
    }

    /// One review + journaled submit. An unsettled outcome is re-read from its original receipt, never re-sent.
    private func submit(scope: L19PlayScope, stationID: Int, evidence: PlayCompletionEvidence) async -> L19CommandOutcome {
        guard let runtime = await ready(scope) else { return .unavailable(.notOpen) }
        if let held = held(runtime, scope: scope) { return held }
        let review: PlayCompletionReview
        do {
            review = try runtime.review(nodeID: stationID, evidence: evidence, context: runtime.interactionContext)
        } catch {
            let refusal = runtime.reviewRefusal(nodeID: stationID, evidence: evidence) ?? PlayReviewRefusal(error: error)
            return .unavailable(refusal == .arrivalRequired ? .scanRequired : .notOpen)
        }
        var kind = "answer"
        if case .scan = evidence { kind = "checkin" }
        await watchingVerdict(kind, runtime: runtime, stationID: stationID) { await runtime.submit(review) }
        if runtime.phase == .reviewing { runtime.cancelReview() }
        if let failed = Self.failure(runtime, stationID: stationID) {
            return .rejected(.server(failed), read: Self.read(runtime, scope: scope))
        }
        if runtime.unresolved || runtime.phase == .unknown {
            // U05-03: the reply was lost or not settled. The reload reads the original receipt by its action id.
            await runtime.load()
            if let failed = Self.failure(runtime, stationID: stationID) {
                return .rejected(.server(failed), read: Self.read(runtime, scope: scope))
            }
            if runtime.unresolved { return .pending(Self.read(runtime, scope: scope)) }
        }
        if case .rejected(_, let message)? = runtime.issue {
            return .rejected(.server(PlayerSafeMessage.display(message) ?? ""), read: Self.read(runtime, scope: scope))
        }
        // r17-L33 / L16: the readback is a kept offline copy from before this command, so it proves nothing.
        if runtime.showsLastGoodRead || runtime.offlineCached { return .pending(Self.read(runtime, scope: scope)) }
        guard let snapshot = runtime.snapshot, let read = Self.read(runtime, scope: scope) else { return .pending(nil) }
        let node = snapshot.result.nodes.first { $0.id == stationID }
        let landed = node.map { snapshot.isDone($0) || $0.arrived == true } ?? false
        return landed ? .confirmed(read) : .rejected(.server(""), read: read)
    }

    /// The scope's coordinator with a current read; nil without a reviewed write path.
    private func ready(_ scope: L19PlayScope) async -> PlayExperienceCoordinator? {
        guard let session, scope.id > 0, let runtime = session.playExperience(for: Self.core(scope)) else { return nil }
        if runtime.snapshot == nil || runtime.phase != .ready || runtime.offlineCached { await runtime.load() }
        // r17-L33: a snapshot kept through an offline reload is for reading only.
        guard runtime.snapshot != nil, !runtime.showsLastGoodRead, !runtime.offlineCached, Self.writesGranted(runtime) else { return nil }
        return runtime
    }

    /// A journaled command whose outcome is still unknown blocks every new one.
    private func held(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19CommandOutcome? {
        runtime.unresolved ? .pending(Self.read(runtime, scope: scope)) : nil
    }

    private func arrivalService(for runtime: PlayExperienceCoordinator) -> PlayArrivalService {
        let key = ObjectIdentifier(runtime)
        if let existing = arrivals[key] { return existing }
        let created = PlayArrivalService(runtime: runtime, location: RuntimeNativeLocationProvider(enabled: true))
        arrivals[key] = created
        return created
    }

    // MARK: Mapping

    static func core(_ scope: L19PlayScope) -> PlaySessionScope {
        switch scope {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        }
    }

    /// `reviewRefusal` answers `.disabled` before any station fact when the classic-completion grant is off.
    private static func writesGranted(_ runtime: PlayExperienceCoordinator) -> Bool {
        runtime.reviewRefusal(nodeID: 0) != .disabled
    }

    private static func failure(_ runtime: PlayExperienceCoordinator, stationID: Int) -> String? {
        guard case .failed(let id, let refusal)? = runtime.submitRecovery, id == stationID else { return nil }
        // r17-L23: the server's words only when they are words for a player.
        return PlayerSafeMessage.display(refusal.message) ?? ""
    }

    private static func read(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19PlayRead? {
        runtime.snapshot.map { read($0, scope: scope, runtime: runtime) }
    }

    private static func read(_ snapshot: PlaySnapshot, scope: L19PlayScope, runtime: PlayExperienceCoordinator?) -> L19PlayRead {
        let result: PlayNodesResult = snapshot.result
        let startID: Int? = PlayFirstArrival.startStop(snapshot: snapshot)?.id
        let stations: [L19PlayStation] = snapshot.visibleNodes.map { (node: PlayNode) -> L19PlayStation in
            // MP utils/game-shell.js lead: the station's hook before its description.
            let story: String = Self.trimmed(node.storyText) ?? Self.trimmed(node.hookText) ?? Self.trimmed(node.description) ?? ""
            let task: PlayNodeTask = PlayNodeTask.resolve(mode: result.mode, node: node)
            let cost: PlayAnswerCost? = task == .answer ? runtime?.answerCost(nodeID: node.id) : nil
            let options: [L19PlayOption] = node.validationMethod == 3
                ? (node.options ?? [:]).sorted { $0.key < $1.key }.map { L19PlayOption(id: $0.key, text: $0.value) }
                : []
            let cooldown: Date? = task == .answer ? runtime?.answerCooldowns[node.id] : nil
            let hints: Bool = task == .answer && Self.hasHints(node, runtime: runtime)
            let said: L19SpokenLine? = runtime.flatMap { Self.said($0, stationID: node.id) }
            return L19PlayStation(
                id: node.id,
                name: Self.trimmed(node.name) ?? "",
                address: Self.trimmed(node.address) ?? "",
                story: story,
                passed: Self.trimmed(node.passText) ?? "",
                done: snapshot.isDone(node),
                locked: snapshot.isLocked(node),
                lockReason: Self.trimmed(snapshot.lockReason(node)),
                task: Self.task(task),
                question: Self.trimmed(node.question) ?? "",
                options: options,
                needsArrival: task == .answer && (node.needScan == true || node.needGPS == true),
                arrived: node.arrived == true,
                kit: Self.needsStationPage(node, task: task, mode: result.mode),
                closed: Self.closedReason(node) != nil,
                closedReason: Self.closedReason(node) ?? "",
                start: node.id == startID,
                located: PlayFirstArrival.hasCoordinates(node),
                answerCost: cost?.line ?? "",
                answerAfter: cooldown,
                outOfTries: cost?.triesExhausted ?? false,
                hints: hints,
                said: said
            )
        }
        let mode: L19PlayMode
        switch result.mode {
        case 1: mode = .story
        case 2: mode = .free
        default: mode = .unknown
        }
        let availability: L19PlayAvailability
        switch snapshot.availability {
        case .active: availability = .active
        case .completed: availability = .completed
        case .registrationRequired: availability = .registrationRequired
        case .unavailable: availability = .unavailable
        case .empty: availability = .empty
        case .unknown: availability = .unknown
        }
        let done: Int = snapshot.displayedDoneCount ?? stations.filter { $0.done }.count
        var activityID: Int?
        if case .activity(let id) = scope { activityID = id }
        return L19PlayRead(
            scope: scope,
            title: Self.trimmed(result.topicName) ?? "",
            summary: Self.trimmed(result.topicDescription) ?? "",
            mode: mode,
            availability: availability,
            stations: stations,
            doneCount: done,
            activityID: activityID,
            canSubmit: runtime.map { Self.writesGranted($0) && !$0.showsLastGoodRead && !$0.offlineCached } ?? false,
            submission: runtime.flatMap(Self.submission),
            retryAllowed: runtime?.canRetryExactBranch ?? false,
            contentVersion: runtime?.contentVersion,
            offline: (runtime?.showsLastGoodRead ?? false) || (runtime?.offlineCached ?? false),
            playUntil: result.playUntilDate,
            inGrace: result.playUntilInGrace == true,
            remainingMeters: result.mode == 1 ? PlayRemainingRoute.meters(in: snapshot) : nil,
            hasStationCodes: Self.hasStationCodes(snapshot)
        )
    }

    /// O5: the server's 已打烊 / closed open state or a weather lock; nil when the place is open or unknown.
    static func closedReason(_ node: PlayNode) -> String? {
        if node.weatherLocked == true { return Self.trimmed(node.lockReason) ?? "" }
        if case .off(let text)? = PlayOpenState.resolve(openStatus: node.openStatus, businessTime: node.businessTime) { return text }
        return nil
    }

    /// MP pages/play `startGame`: a station with `advancedConfig` opens advanced-game first; photo, preference and
    /// sensor tasks have their own task page. City story only; the rest stays on the L19 sheet.
    static func needsStationPage(_ node: PlayNode, task: PlayNodeTask, mode: Int?) -> Bool {
        guard mode == 1 else { return false }
        return node.hasAdvancedPrerequisite || ![.answer, .arrive, .scan].contains(task)
    }

    private static func said(_ runtime: PlayExperienceCoordinator, stationID: Int) -> L19SpokenLine? {
        guard case .failed(let id, let refusal)? = runtime.submitRecovery, id == stationID else { return nil }
        return refusal.reactiveLine.map(spoken)
    }

    /// The same two sources the station page draws hints from: the run's help ladder, else the station's own hint rows.
    private static func hasHints(_ node: PlayNode, runtime: PlayExperienceCoordinator?) -> Bool {
        guard let runtime else { return false }
        let extra = runtime.extras[node.id]
        return runtime.helpClient(nodeID: node.id) != nil || extra?.hintLocked == true || extra?.puzzleScoring == true
    }

    private static func task(_ task: PlayNodeTask) -> L19StationTask {
        switch task {
        case .arrive: return .arrive
        case .answer: return .answer
        case .scan: return .scan
        default: return .other
        }
    }

    private static func submission(_ runtime: PlayExperienceCoordinator) -> L19Submission? {
        switch runtime.submitRecovery {
        case .checking(let id)?: return .checking(stationID: id)
        case .pending(let id)?: return .pending(stationID: id)
        case .confirmed(let id)?: return .confirmed(stationID: id)
        case .failed(let id, let refusal)?: return .failed(stationID: id, message: PlayerSafeMessage.display(refusal.message) ?? "")
        case .conflict?, nil: return runtime.unresolved ? .pending(stationID: 0) : nil
        }
    }

    private static func refusal(_ rejection: PlayArrivalRejection) -> L19Refusal {
        // r17 L06: how far off beats a bare "too far" sentence.
        if rejection.reason == .tooFar, let meters = rejection.distanceMeters { return .tooFar(meters: meters) }
        if let message = PlayerSafeMessage.display(rejection.message) { return .server(message) }
        switch rejection.reason {
        case .tooFar: return .tooFar(meters: rejection.distanceMeters)
        case .accuracyLow: return .accuracyLow
        case .locationMissing: return .locationOff
        case .scanRequired: return .scanRequired
        case .server: return .server("")
        }
    }

    static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed: String = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

@MainActor enum L19GamesLiveRegistration {
    static func register(_ session: AppSession) {
        #if DEBUG
        // DEBUG `--fixture-world`: the gameplay fixture (bundled in Debug only) is the L19 data source, so testers can
        // play every theme without server fixtures; `--look themeN` / `fam.pal.font.tN` opens a theme in a look.
        L19LaunchLook.installFromArguments()
        if L19FixtureWorld.launchRequested, L19FixtureWorld.installFromBundle(.main) { return }
        #endif
        CheinData.register(L19GamesData.self, L19GamesUsage(L19GamesLive(session: session), owner: { [weak session] in session?.account?.id },
                                                            record: { [weak session] in session?.recordUsage($0) }))
    }
}
