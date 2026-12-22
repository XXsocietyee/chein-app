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
    private weak var session: AppSession?
    private var arrivals: [ObjectIdentifier: PlayArrivalService] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var l19SignedIn: Bool { session?.isSignedIn ?? false }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        guard let session, scope.id > 0 else { return .empty }
        let core = Self.core(scope)
        if let runtime = session.playExperience(for: core) {
            await runtime.load()
            if let snapshot = runtime.snapshot {
                return .loaded(Self.read(snapshot, scope: scope, runtime: runtime))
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
                return .failed(message: "")
            }
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: Commands

    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
        guard let runtime = await ready(scope) else { return .unavailable(.notOpen) }
        if let held = held(runtime, scope: scope) { return held }
        let arrival = arrivalService(for: runtime)
        guard arrival.offer(for: stationID) != nil else { return .unavailable(.scanRequired) }
        await arrival.arrive(nodeID: stationID, context: runtime.interactionContext)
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
        return AnyView(PlayLiveStationPage(session: session, scope: Self.core(scope), nodeID: stationID))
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
        await runtime.submit(review)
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
            return .rejected(.server(message ?? ""), read: Self.read(runtime, scope: scope))
        }
        guard let snapshot = runtime.snapshot, let read = Self.read(runtime, scope: scope) else { return .pending(nil) }
        let node = snapshot.result.nodes.first { $0.id == stationID }
        let landed = node.map { snapshot.isDone($0) || $0.arrived == true } ?? false
        return landed ? .confirmed(read) : .rejected(.server(""), read: read)
    }

    /// The scope's coordinator with a current read; nil without a reviewed write path.
    private func ready(_ scope: L19PlayScope) async -> PlayExperienceCoordinator? {
        guard let session, scope.id > 0, let runtime = session.playExperience(for: Self.core(scope)) else { return nil }
        if runtime.snapshot == nil || runtime.phase != .ready { await runtime.load() }
        guard runtime.snapshot != nil, Self.writesGranted(runtime) else { return nil }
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

    private static func core(_ scope: L19PlayScope) -> PlaySessionScope {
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
        return refusal.message ?? ""
    }

    private static func read(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19PlayRead? {
        runtime.snapshot.map { read($0, scope: scope, runtime: runtime) }
    }

    private static func read(_ snapshot: PlaySnapshot, scope: L19PlayScope, runtime: PlayExperienceCoordinator?) -> L19PlayRead {
        let result: PlayNodesResult = snapshot.result
        let stations: [L19PlayStation] = snapshot.visibleNodes.map { (node: PlayNode) -> L19PlayStation in
            // MP utils/game-shell.js lead: the station's hook before its description.
            let story: String = Self.trimmed(node.storyText) ?? Self.trimmed(node.hookText) ?? Self.trimmed(node.description) ?? ""
            let task: PlayNodeTask = PlayNodeTask.resolve(mode: result.mode, node: node)
            let options: [L19PlayOption] = node.validationMethod == 3
                ? (node.options ?? [:]).sorted { $0.key < $1.key }.map { L19PlayOption(id: $0.key, text: $0.value) }
                : []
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
                kit: Self.needsStationPage(node, task: task, mode: result.mode)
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
            canSubmit: runtime.map(Self.writesGranted) ?? false,
            submission: runtime.flatMap(Self.submission)
        )
    }

    /// MP pages/play `startGame`: a station with `advancedConfig` opens advanced-game first; photo, preference and
    /// sensor tasks have their own task page. City story only; the rest stays on the L19 sheet.
    static func needsStationPage(_ node: PlayNode, task: PlayNodeTask, mode: Int?) -> Bool {
        guard mode == 1 else { return false }
        return node.hasAdvancedPrerequisite || ![.answer, .arrive, .scan].contains(task)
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
        case .failed(let id, let refusal)?: return .failed(stationID: id, message: refusal.message ?? "")
        case .conflict?, nil: return runtime.unresolved ? .pending(stationID: 0) : nil
        }
    }

    private static func refusal(_ rejection: PlayArrivalRejection) -> L19Refusal {
        if let message = rejection.message, !message.isEmpty { return .server(message) }
        switch rejection.reason {
        case .tooFar: return .tooFar(meters: rejection.distanceMeters)
        case .accuracyLow: return .accuracyLow
        case .locationMissing: return .locationOff
        case .scanRequired: return .scanRequired
        case .server: return .server("")
        }
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed: String = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// Live data for the 队伍 panel over 城市定向 (ui-1 live-team, CheinUI `L19TeamPanelData`). It only reads what the app
/// already reads for a running play session and keeps no second copy of it:
/// - team: `PlayExperienceCoordinator.probeLead` (`GET api/club/lead/team-progress`, the same runtime as `l19Play`);
/// - rank: `readLeaderboard()` (`GET api/play/leaderboard`, `me.rank`);
/// - 联系主办 / 联系商家: `PlayContact.read` (`GET api/play/contact`), as `PlayContactReader` reads it;
/// - sending: `PlayerGapService.leadBroadcast` (`POST api/club/lead/broadcast`), as the old 游玩工具 sheet sends it.
/// Positions have no client yet (server draft): `l19TeamPositions` keeps the protocol's nil.
@MainActor final class L19TeamPanelLive: L19TeamPanelData {
    private weak var session: AppSession?
    /// Keys whose reply was lost, with their text: a retry reads the team first and never sends a landed line twice.
    private var unsettled: [String: String] = [:]
    private var sending = false
    private var owner: String?

    init(session: AppSession) {
        self.session = session
    }

    var l19TeamOwner: String? {
        guard let context = session?.currentRuntimeDependencyContext else { return nil }
        let now = "\(context.session.accountID):\(context.session.epoch)"
        if now != owner { owner = now; unsettled = [:] }
        return now
    }

    var l19TeamPollSeconds: Double { Double(PlayLeadProgressPolling.intervalNanoseconds) / 1_000_000_000 }

    func l19Team(scope: L19PlayScope) async -> CheinLoad<L19TeamRead> {
        guard case .activity(let activityID) = scope, activityID > 0, let session, let accountID = session.account?.id,
              let runtime = session.playExperience(for: .activity(activityID)) else { return .empty }
        if runtime.interactionContext == nil, runtime.snapshot == nil { await runtime.load() }
        // Not ready (a command is settling, the session changed): keep what the panel shows.
        guard let context = runtime.interactionContext else { return .failed(message: "") }
        await runtime.probeLead(context: context)
        if runtime.leadReadFailed { return .failed(message: "") }
        guard let lead = runtime.lead, lead.exists, !lead.members.isEmpty else { return .empty }
        return .loaded(Self.team(lead, accountID: accountID, canSend: session.playerGapService != nil))
    }

    func l19TeamRank(scope: L19PlayScope) async -> Int? {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)), runtime.snapshot != nil,
              let board = try? await runtime.readLeaderboard() else { return nil }
        return board.me.rank
    }

    func l19TeamContact(scope: L19PlayScope) async -> L19TeamContactRead? {
        guard let session, (session.account?.id ?? 0) > 0, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration,
              let client = try? PlayRuntimeClient(configuration: api, transport: session.runtimeHTTPTransport, token: token) else { return nil }
        let core = Self.core(scope)
        let node = session.playExperience(for: core)?.snapshot.flatMap { PlayTaskSummaryPresentation(snapshot: $0).currentNodeID }
        guard let contact = await PlayContact.read(client: client, scope: core, currentNodeID: node) else { return nil }
        return L19TeamContactRead(merchant: contact.merchant, name: contact.name, phone: contact.phone)
    }

    func l19TeamBroadcast(scope: L19PlayScope, text: String, key: String) async -> L19TeamSendOutcome {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sending, !line.isEmpty, line.count <= 50, case .activity(let activityID) = scope, activityID > 0,
              let session, let accountID = session.account?.id, let service = session.playerGapService,
              let runtime = session.playExperience(for: .activity(activityID)),
              runtime.lead?.allows(.broadcast, accountID: accountID) == true else { return .unavailable }
        sending = true
        defer { sending = false }
        // A retry of a lost reply: the team's line already being this text means it landed. The route takes no key.
        if unsettled[key] != nil, let context = runtime.interactionContext {
            await runtime.probeLead(context: context)
            if !runtime.leadReadFailed, runtime.lead?.broadcast?.trimmingCharacters(in: .whitespacesAndNewlines) == line {
                unsettled[key] = nil
                return .sent
            }
        }
        let reply = await service.leadBroadcast(activityID: activityID, text: line)
        switch reply {
        case .ok:
            unsettled[key] = nil
            // MP `leadBroadcast` reads the team progress again.
            if let context = runtime.interactionContext { await runtime.probeLead(context: context) }
            return .sent
        case .refused(_, let message):
            unsettled[key] = nil
            return .refused(PlayerGapReply.sentence(message) ?? "")
        case .unauthorized:
            unsettled[key] = nil
            return .unavailable
        case .retryable(let message):
            unsettled[key] = line
            return .unknown(PlayerGapReply.sentence(message))
        case .unknown:
            unsettled[key] = line
            return .unknown(nil)
        }
    }

    // MARK: Mapping

    static func team(_ lead: PlayLeadProgress, accountID: Int, canSend: Bool) -> L19TeamRead {
        L19TeamRead(
            members: lead.members.map { member in
                L19TeamMemberRead(id: member.id, name: member.name, arrived: member.arrived, isLeader: member.isLeader, isMe: member.id == accountID)
            },
            total: lead.total.flatMap { $0 > 0 ? $0 : nil },
            canBroadcast: canSend && lead.allows(.broadcast, accountID: accountID),
            broadcast: lead.broadcast
        )
    }

    private static func core(_ scope: L19PlayScope) -> PlaySessionScope {
        switch scope {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        }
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
        CheinData.register(L19GamesData.self, L19GamesLive(session: session))
        CheinData.register(L19TeamPanelData.self, L19TeamPanelLive(session: session))
    }
}
