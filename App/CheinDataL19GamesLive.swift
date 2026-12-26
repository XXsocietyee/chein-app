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
    /// ui-1 play-story: branch kits read this launch (per scope, station ids). `ended`: the station page and its base
    /// task follow; `open`: read, not ended, so the story shows the entry card. Memory only; a branch not read yet shows
    /// no entry card (reading it would start the playkit session, a write), its station card still opens the fork.
    private var endedForks: [L19PlayScope: Set<Int>] = [:]
    private var openForks: [L19PlayScope: Set<Int>] = [:]
    private var forkOwners: [L19PlayScope: String] = [:]
    /// Another member or another run starts with no branch read yet.
    private func keepForks(scope: L19PlayScope, run: Int?) {
        let owner = "\(l19AccountKey ?? "")#\(run ?? 0)"
        guard forkOwners[scope] != owner else { return }
        forgetForks(scope: scope)
        forkOwners[scope] = owner
    }
    /// The end of a run: ending, next route, post, play again (PlayLiveFinish.swift).
    let finish: PlayLiveFinish

    /// games-1226 S: hints, report and a refused arrival on the stop sheet (PlayLiveStopHelp.swift).
    private let stopHelp: PlayLiveStopHelp

    init(session: AppSession) {
        self.session = session
        finish = PlayLiveFinish(session: session)
        stopHelp = PlayLiveStopHelp(session: session)
    }

    /// A new run of the same play starts with no branch read yet.
    func forgetForks(scope: L19PlayScope) {
        endedForks[scope] = nil
        openForks[scope] = nil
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
        if runtime.unresolved { return .pending(Self.read(runtime, scope: scope)) }
        return Self.read(runtime, scope: scope).map(L19CommandOutcome.confirmed) ?? .pending(nil)
    }

    /// O5: pause a running city-orientation clock (durable pause record); the completion journal stays as it is.
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)) else { return true }
        // A clock that is not running has nothing to save here: finished stops are on the server.
        guard runtime.clock.phase == .running else { return true }
        guard runtime.canManageRun else { return false }
        await runtime.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Int64(Date().timeIntervalSince1970 * 1000))
        // `pauseRun` returns without a word when it may not pause; the clock then still runs.
        return runtime.clock.phase != .running && !runtime.remoteRunSaveFailed
    }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        guard let session, scope.id > 0 else { return .empty }
        let core = Self.core(scope)
        if let runtime = session.playExperience(for: core) {
            await runtime.load()
            if let snapshot = runtime.snapshot {
                keepForks(scope: scope, run: snapshot.route?.sessionID)
                return .loaded(Self.read(snapshot, scope: scope, runtime: runtime)
                    .markingForks(ended: endedForks[scope] ?? [], open: openForks[scope] ?? [])
                    .markingLastGood(runtime.showsLastGoodRead))
            }
            if case .rejected(let code, let message)? = runtime.issue { return Self.refused(code, message: message, scope: scope) }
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

    /// The server answered and said no. 402 asks for a ticket (MP pages/play `needPass`), a busy server is worth another
    /// try, and anything else shows its own reason; none of them is an expired link.
    static func refused(_ code: Int, message: String?, scope: L19PlayScope) -> CheinLoad<L19PlayRead> {
        if [408, 429, 502, 503, 504].contains(code) { return .failed(message: "") }
        let chinese = AppLanguage.interfaceIsChinese(.current)
        let own = chinese ? "暂时无法打开这个玩法" : "This play can't be opened right now"
        return .loaded(L19PlayRead(scope: scope, title: "", summary: "", mode: .unknown,
                                   availability: code == 402 ? .ticketRequired : .unavailable, stations: [], doneCount: 0, activityID: nil,
                                   unavailableNote: PlayServerReason.line(message, own: own, chinese: chinese)))
    }

    // MARK: Commands

    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
        guard let runtime = await ready(scope) else { return .unavailable(.notOpen) }
        if let held = held(runtime, scope: scope) { return held }
        let arrival = arrivalService(for: runtime)
        guard arrival.offer(for: stationID) != nil else { return .unavailable(.scanRequired) }
        await arrival.arrive(nodeID: stationID, context: runtime.interactionContext)
        if let unsent = arrival.unsent { return Self.unsent(unsent) }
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
        // QA-091: the coordinator adds the current fix when this answer would start the run (`answerFix`).
        await submit(scope: scope, stationID: stationID, evidence: .answer(answer))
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

    // MARK: Help on the stop sheet (games-1226 S)

    func l19OffersHelp(scope: L19PlayScope, stationID: Int) async -> Bool {
        await stopHelp.offersHelp(scope: Self.core(scope), nodeID: stationID)
    }

    func l19StopHelp(scope: L19PlayScope, stationID: Int, changed: @escaping () -> Void, close: @escaping () -> Void) -> AnyView? {
        stopHelp.helpPage(scope: Self.core(scope), nodeID: stationID, changed: changed, close: close)
    }

    func l19RefusedArrival(scope: L19PlayScope, stationID: Int, ways: L19RefusedArrivalWays) -> AnyView? {
        stopHelp.refusedArrival(scope: Self.core(scope), nodeID: stationID, ways: ways)
    }

    func l19ReportIssue(scope: L19PlayScope, stationID: Int, close: @escaping () -> Void) -> AnyView? {
        stopHelp.reportSheet(scope: Self.core(scope), nodeID: stationID, close: close)
    }

    // MARK: Tools (PlayLiveTools.swift: which exist for this run, and their pages)

    func l19Tools(scope: L19PlayScope) -> [L19LiveTool] {
        session.map { PlayLiveTools.of($0).tools(scope: Self.core(scope)) } ?? []
    }

    func l19ToolPage(scope: L19PlayScope, tool: L19LiveToolID) -> AnyView? {
        session.flatMap { PlayLiveTools.of($0).page(tool, scope: Self.core(scope)) }
    }

    func l19SetTool(scope: L19PlayScope, tool: L19LiveToolID, on: Bool) {
        if tool == .reminder { PlayLiveWalkReminder.shared.set(on) }
    }

    func l19RunHost(scope: L19PlayScope) -> AnyView? {
        guard let session else { return nil }
        let core = Self.core(scope)
        return AnyView(ZStack {
            PlayLiveWalkHost(session: session, scope: core)
            // Only an activity has a team.
            if case .activity = scope { PlayLiveTeamHost(session: session, scope: core) }
        })
    }

    // MARK: Fork (ui-1 play-story)
    //
    // The station page (`PlayLiveStationPage` → `PlayKitScreen.branchForm`) already sends `CHOOSE` through the station's
    // `PlayAdvancedCoordinator`. The fork card uses that same coordinator (same retained instance per scope and
    // station), so there is one submit path and one frozen idempotency key per command.

    func l19StoryFork(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19StoryForkRead> {
        guard let advanced = forkRuntime(scope, stationID: stationID) else { return .empty }
        if advanced.state == nil { await advanced.start() }
        if advanced.phase == "unknown" { await advanced.recover() }
        guard let state = advanced.state else {
            return advanced.phase == "disabled" || advanced.issue == .unsupported || advanced.issue == .disabled ? .empty : .failed(message: "")
        }
        let segment = Self.branchSegment(state)
        guard segment.object != nil else { return .empty }
        let projection = PlayKitScreenProjection(kind: .branch, segment: segment)
        if projection.complete {
            // As PlayExperienceNodeView: hand the final kit state to the run so the base task can be passed, and
            // stop treating the station as an open fork (no entry card, the station page opens).
            if let runtime = session?.playExperience(for: Self.core(scope)) {
                try? runtime.acceptAdvanced(state, context: runtime.interactionContext)
            }
            endedForks[scope, default: []].insert(stationID)
            openForks[scope]?.remove(stationID)
        } else {
            openForks[scope, default: []].insert(stationID)
        }
        let step = segment["currentStep"]
        let options = projection.options.map { option in
            L19StoryForkOption(id: option.id, text: option.label)
        }
        return .loaded(L19StoryForkRead(
            stationID: stationID,
            title: Self.trimmed(step["title"].text) ?? "",
            body: Self.trimmed(step["body"].text) ?? "",
            options: options,
            ended: projection.complete,
            unsettled: advanced.pending != nil || ["unknown", "retryable"].contains(advanced.phase),
            otherKits: Self.hasOtherKits(state),
            // The frozen command keeps its payload: a CHOOSE carries the option it sent (`optionId`).
            sentOptionID: advanced.pending.flatMap { $0.action == "CHOOSE" ? Self.trimmed($0.payload["optionId"]?.text) : nil }
        ))
    }

    func l19ChooseFork(scope: L19PlayScope, stationID: Int, optionID: String) async -> L19StoryForkOutcome {
        guard let advanced = forkRuntime(scope, stationID: stationID), advanced.state != nil else { return .unavailable }
        // One submit at a time; an unsettled command is only ever retried with its own key.
        if advanced.pending != nil || ["unknown", "retryable", "submitting"].contains(advanced.phase) { return .unknown }
        let review: PlayKitActionReview
        do {
            review = try advanced.review(kind: "branch", action: "CHOOSE", detail: ["optionId": .string(optionID)])
        } catch PlayExperienceError.staleSession {
            await advanced.refreshAuthoritative()
            return .conflict
        } catch {
            return .unavailable
        }
        let sent = await advanced.submit(review)
        return await Self.forkOutcome(advanced, sent: sent)
    }

    func l19RetryFork(scope: L19PlayScope, stationID: Int) async -> L19StoryForkOutcome {
        guard let advanced = forkRuntime(scope, stationID: stationID) else { return .unavailable }
        if advanced.phase == "unknown" { await advanced.recover() }
        if advanced.phase == "retryable" { await advanced.retryExact() }
        return await Self.forkOutcome(advanced, sent: advanced.pending == nil && advanced.phase == "ready" && !advanced.wasRefused)
    }

    /// The station's retained playkit coordinator, exactly as `PlayLiveStationPage` asks for it.
    private func forkRuntime(_ scope: L19PlayScope, stationID: Int) -> PlayAdvancedCoordinator? {
        guard let session, stationID > 0 else { return nil }
        let core = Self.core(scope)
        guard let runtime = session.playExperience(for: core) else { return nil }
        return session.playAdvanced(scope: core, nodeID: stationID, topicID: runtime.snapshot?.result.topicID, lifetime: runtime.makeInteractionLifetime())
    }

    /// The refusal is read before the unsettled check: with the durable store a refused CHOOSE keeps its pending
    /// command (same key, exact retry only), but the player must still read the server's words.
    private static func forkOutcome(_ advanced: PlayAdvancedCoordinator, sent: Bool) async -> L19StoryForkOutcome {
        var refusal: String?
        if case .rejected(_, let message)? = advanced.issue { refusal = message.flatMap { PlayerSafeMessage.display($0) } ?? "" }
        let stale = advanced.issue == .staleSession
        let outcome = L19StoryForkOutcome.settle(
            sent: sent, refusal: refusal, stale: stale,
            unavailable: advanced.issue.map { [PlayExperienceError.disabled, .unauthorized, .unsupported].contains($0) } ?? false,
            unsettled: advanced.pending != nil || ["unknown", "retryable"].contains(advanced.phase))
        if outcome == .conflict { await advanced.refreshAuthoritative() }
        return outcome
    }

    /// The kit state has parts besides the branch (another playkit segment, or another enabled config section such as
    /// a dice or a timer): the card links to the station page, where `PlayAdvancedView` carries them.
    private static func hasOtherKits(_ state: PlayAdvancedState) -> Bool {
        if state.playKit.object?.contains(where: { $0.key != "branch" && $0.value.object != nil }) == true { return true }
        return state.config.object?.contains(where: { $0.key != "branch" && $0.value["enabled"].bool == true }) == true
    }

    /// Same segment choice as `PlayAdvancedCoordinator.review`: the playkit copy first, else the mechanical branch.
    private static func branchSegment(_ state: PlayAdvancedState) -> PlayWireValue {
        state.playKit["branch"].object != nil ? state.playKit["branch"] : state.branch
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
        if let unsent = runtime.submitUnsent { return Self.unsent(unsent) }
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
        guard let snapshot = runtime.snapshot, let read = Self.read(runtime, scope: scope) else { return .pending(nil) }
        let node = snapshot.result.nodes.first { $0.id == stationID }
        // A refusal was settled above: the server took the command. A read that does not show it yet (an old read
        // offline, a kit still open) waits for confirmation (已提交，等待确认), never 未通过.
        return Self.landed(node, in: snapshot, evidence: evidence) ? .confirmed(read) : .pending(read)
    }

    /// The command never left the phone, so nothing waits for confirmation. The station stays open with what the player
    /// typed, and the next tap sends a new command.
    static func unsent(_ error: PlayExperienceError) -> L19CommandOutcome {
        switch error {
        case .unknownResult, .malformed: return .unavailable(.network)
        case .unauthorized: return .unavailable(.signedOut)
        // The only input checked this late is the position (missing its accuracy, or older than 30 s).
        case .invalidAction: return .unavailable(.accuracyLow)
        case .rejected(_, let message): return .unavailable(.server(trimmed(message) ?? ""))
        case .disabled, .staleSession, .busy, .unsupported, .persistenceUnavailable: return .unavailable(.server(""))
        }
    }

    /// A submit landed when the server's read shows its effect: an answer only by the station being done (an arrival
    /// from before is no receipt for the answer, so the page never says 已确认到达 for it); a code also by the arrival
    /// it proves.
    static func landed(_ node: PlayNode?, in snapshot: PlaySnapshot, evidence: PlayCompletionEvidence) -> Bool {
        guard let node else { return false }
        if snapshot.isDone(node) { return true }
        if case .answer = evidence { return false }
        return node.arrived == true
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
        // A wrong answer keeps the author's own text.
        return (refusal.answerWrong ? refusal.message : PlayerSafeMessage.display(refusal.message)) ?? ""
    }

    /// The server's station coordinates for the run page's map and 开始导航 (read only; nothing is sent).
    private static func placed(_ stations: [L19PlayStation], _ snapshot: PlaySnapshot) -> [L19PlayStation] {
        stations.map { (station: L19PlayStation) -> L19PlayStation in
            let node: PlayNode? = snapshot.visibleNodes.first { $0.id == station.id }
            return station.placed(latitude: node?.latitude, longitude: node?.longitude)
        }
    }

    private static func read(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19PlayRead? {
        runtime.snapshot.map { read($0, scope: scope, runtime: runtime) }
    }

    private static func read(_ snapshot: PlaySnapshot, scope: L19PlayScope, runtime: PlayExperienceCoordinator?) -> L19PlayRead {
        let result: PlayNodesResult = snapshot.result
        let stations: [L19PlayStation] = snapshot.visibleNodes.map { (node: PlayNode) -> L19PlayStation in
            // MP utils/game-shell.js lead: story, then hook, then description. Seed labels stay hidden.
            let story: String = node.playerLead ?? ""
            let task: PlayNodeTask = PlayNodeTask.resolve(mode: result.mode, node: node)
            let options: [L19PlayOption] = node.validationMethod == 3
                ? (node.options ?? [:]).sorted { $0.key < $1.key }.map { L19PlayOption(id: $0.key, text: $0.value) }
                : []
            return L19PlayStation(
                id: node.id,
                name: node.playerName ?? "",
                address: Self.trimmed(node.address) ?? "",
                story: story,
                passed: Self.trimmed(node.passText) ?? "",
                done: snapshot.isDone(node),
                locked: snapshot.isLocked(node),
                lockReason: Self.trimmed(CityOrientationServerLine.lockReason(node, in: snapshot, locale: Locale(identifier: W8Text.isChinese ? "zh-Hans" : "en"))),
                task: Self.task(task),
                question: Self.trimmed(node.question) ?? "",
                options: options,
                needsArrival: task == .answer && (node.needScan == true || node.needGPS == true),
                arrived: node.arrived == true,
                kit: Self.needsStationPage(node, task: task, mode: result.mode),
                closed: Self.closedReason(node) != nil,
                closedReason: Self.closedReason(node) ?? "",
                fork: result.mode == 1 && Self.hasBranchKit(node),
                chapterID: node.chapterID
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
            stations: Self.placed(stations, snapshot),
            doneCount: done,
            activityID: activityID,
            canSubmit: runtime.map(Self.writesGranted) ?? false,
            submission: runtime.flatMap(Self.submission),
            retryAllowed: runtime?.canRetryExactBranch ?? false,
            contentVersion: runtime?.contentVersion,
            narrations: result.chapters.compactMap { L19ChapterNarration(id: $0.id, title: Self.trimmed($0.name) ?? "", rawURL: $0.audioURL) },
            decisions: (snapshot.route?.decisionLog?.entries ?? []).map {
                L19StoryDecision(fromStationID: $0.fromNodeID, toStationID: $0.toNodeID, time: $0.recordedAt?.displayText)
            },
            chapters: chapters(snapshot, variables: runtime?.storyVariables ?? [:]),
            // 已结束 only when the route says so; any other unplayable state shows the server's own line.
            over: PlayRunRouteNotice.of(snapshot.route) == .ended,
            unavailableNote: PlayRunRouteNotice.timeLine(result)
        )
    }

    /// ui-1 play-chapter: the run's chapters in server order. A chapter is open by the app's one rule
    /// (`ChapterArrivalLock`, FE-STORY 7.14): a stop of that chapter was reached (visited, arrived or done) and the
    /// server has not locked it; a missing `chapterLocked` with no stop reached stays locked. Locked chapters keep only
    /// their number and the server's title (`L19PlayChapter` drops the rest).
    static func chapters(_ snapshot: PlaySnapshot, variables: [String: PlayWireValue] = [:]) -> [L19PlayChapter] {
        let result: PlayNodesResult = snapshot.result
        return result.chapters.enumerated().map { (pair: (offset: Int, element: PlayChapter)) -> L19PlayChapter in
            let index: Int = pair.offset
            let chapter: PlayChapter = pair.element
            let nodes: [PlayNode] = snapshot.visibleNodes.filter { $0.chapterID == chapter.id }
            let reached: Bool = nodes.contains { node in
                (snapshot.isVisited(node) && !snapshot.isStoryLocked(node)) || snapshot.isDone(node) || node.arrived == true
            }
            let title: String? = Self.trimmed(chapter.name)
            return L19PlayChapter(
                id: chapter.id,
                number: index + 1,
                title: title,
                text: chapter.description.map { ChapterStoryProjection.substitute($0, variables: variables) },
                pictureURL: chapter.images.first,
                narration: L19ChapterNarration(id: chapter.id, title: title ?? "", rawURL: chapter.audioURL),
                open: ChapterArrivalLock.opens(arrivedAtStop: reached, chapterLocked: chapter.chapterLocked)
            )
        }
    }

    /// ui-1 play-story: the station's `advancedConfigJson` has an enabled `branch` section (MP advanced-game branch).
    static func hasBranchKit(_ node: PlayNode) -> Bool {
        guard var value = node.advancedConfig else { return false }
        if case .string(let encoded) = value {
            guard let decoded = try? JSONDecoder().decode(PlayJSONValue.self, from: Data(encoded.utf8)) else { return false }
            value = decoded
        }
        guard case .object(let fields) = value, case .object(let branch)? = fields["branch"], case .bool(true)? = branch["enabled"] else { return false }
        return true
    }


    /// O5: the server's 已打烊 / closed open state or a weather lock; nil when the place is open or unknown.
    static func closedReason(_ node: PlayNode) -> String? {
        if node.weatherLocked == true { return Self.trimmed(node.lockReason) ?? "" }
        if case .off(let text)? = PlayOpenState.resolve(openStatus: node.openStatus, businessTime: node.businessTime) { return text }
        return nil
    }

    /// MP pages/play `startGame`: a station with `advancedConfig` opens advanced-game first; photo, preference and
    /// sensor tasks have their own task page. Free explore (mode 2) is a shop stop: arrival, photo, this store's
    /// consent and the redemption code, so its station page opens the store page (`PlayLiveShopStop`). Any other task the
    /// L19 sheet cannot finish also opens that page so the player is never left on a banner with no action.
    static func needsStationPage(_ node: PlayNode, task: PlayNodeTask, mode: Int?) -> Bool {
        if PlayLiveShopStop.isShop(mode: mode) { return true }
        // QA-482: the server offers a check between arrival and the answer, and only the station page can roll it.
        // A stop that is done on arrival never gets one (as in the mini-program), so it keeps the sheet.
        if task == .answer && node.hasEnabledCheck { return true }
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
        case .failed(let id, let refusal)?: return .failed(stationID: id, message: (refusal.answerWrong ? refusal.message : PlayerSafeMessage.display(refusal.message)) ?? "")
        case .conflict?, nil: return runtime.unresolved ? .pending(stationID: 0) : nil
        }
    }

    private static func refusal(_ rejection: PlayArrivalRejection) -> L19Refusal {
        if let message = PlayerSafeMessage.display(rejection.message) { return .server(message) }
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
        let live = L19GamesLive(session: session)
        PlayLiveFinish.live = live
        CheinData.register(L19GamesData.self, L19GamesUsage(live, owner: { [weak session] in session?.account?.id },
                                                            record: { [weak session] in session?.recordUsage($0) }))
        CheinData.register(L19TeamPanelData.self, L19TeamPanelLive(session: session))
        CheinData.register(L19PlayInviteData.self, L19PlayInviteLive(session: session))
    }
}

extension PlayAnswerFix {
    /// QA-091: like the mini-program, an answer that would start the run carries the current fix; without it the server
    /// refuses it (开局前请先开启定位). No fix (denied, unavailable) is nil.
    @MainActor static func current() async -> PlayAnswerFix? {
        guard let fix = try? await RoamDeviceFixGCJ.currentGCJ02Fix(provider: RuntimeNativeLocationProvider(enabled: true)) else { return nil }
        return PlayAnswerFix(longitude: fix.coordinate.longitude, latitude: fix.coordinate.latitude, accuracyMeters: fix.accuracyMeters)
    }
}
