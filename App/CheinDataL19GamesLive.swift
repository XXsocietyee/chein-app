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

    /// 七种题：这次启动里问过服务器的站（账号｜局｜站）；逐项判用不了的站；逐项判过的站；交过、已有结果的编号；要到一半的提示的编号。都只在内存里。
    private var questionAsked: Set<String> = []
    private var stepwiseOff: Set<String> = []
    private var stepped: Set<String> = []
    private var questionSettled: [String: Data] = [:]
    private var hintRequests: [String: String] = [:]

    /// 工具卡：正在读的那几份（菜单和卡同时要，只读一次）；服务器说过没开背包的局；背包写入的协调器。都只在内存里。
    private var toolsReads: [String: Task<CheinLoad<L19StoryToolsRead>, Never>] = [:]
    private var toolsBagless: Set<String> = []
    private let toolsAuxiliary = PlayThemeAuxiliaryStore()
    /// The dice journal and the menu must use the same server session for this account and route.
    private var storySessions: [L19PlayScope: (key: String, route: Int?, id: String)] = [:]
    /// 掷骰接口要 `topicId`，活动局的页面不知道。重读时快照会先清空，读到过的记在这里。
    private var runTopics: [L19PlayScope: Int] = [:]

    init(session: AppSession) {
        self.session = session
        finish = PlayLiveFinish(session: session)
        stopHelp = PlayLiveStopHelp(session: session)
    }

    /// A new run of the same play starts with no branch read yet.
    func forgetForks(scope: L19PlayScope) {
        storySessions[scope] = nil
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
        guard runtime.canRetryExactBranch else { return .pending(readBack(runtime, scope: scope)) }
        await runtime.retryExactBranchAfterReadback()
        if let failed = Self.failure(runtime, stationID: runtime.submitRecovery?.nodeID ?? 0) {
            return .rejected(.server(failed), read: readBack(runtime, scope: scope))
        }
        if runtime.unresolved { return .pending(readBack(runtime, scope: scope)) }
        return readBack(runtime, scope: scope).map(L19CommandOutcome.confirmed) ?? .pending(nil)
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
                return .loaded(Self.read(snapshot, scope: scope, runtime: runtime, hosts: session.playKitArtworkHosts)
                    .markingForks(ended: endedForks[scope] ?? [], open: openForks[scope] ?? [])
                    .markingLastGood(runtime.showsLastGoodRead || runtime.offlineCached))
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

    /// The server answered and said no. 402 asks for a ticket (MP pages/play `needPass`). A busy server, a sign-in that
    /// ran out and a 500 without a sentence are worth another try. The server also refuses for its own reasons with 500
    /// and a sentence (活动已暂停): that, and anything else, shows the reason. None of them is an expired link.
    static func refused(_ code: Int, message: String?, scope: L19PlayScope) -> CheinLoad<L19PlayRead> {
        if [401, 408, 429].contains(code) || code > 500 { return .failed(message: "") }
        if code == 500, PlayerSafeMessage.display(message) == nil { return .failed(message: "") }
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
        if runtime.offlineCached { return .unavailable(.network) }
        var arrival = arrivalService(for: runtime)
        if arrival.phase == .unknown {
            // The run has settled (`held` above), so nothing waits for that arrival any more; the next stop's is a new one.
            arrivals[ObjectIdentifier(runtime)] = nil
            arrival = arrivalService(for: runtime)
        }
        guard arrival.offer(for: stationID) != nil else { return .unavailable(.scanRequired) }
        await arrival.arrive(nodeID: stationID, context: runtime.interactionContext)
        if let unsent = arrival.unsent { return Self.unsent(unsent) }
        let read = readBack(runtime, scope: scope)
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
        guard let session, stationID > 0, let runtime = session.playExperience(for: Self.core(scope)) else { return nil }
        let page = PlayLiveStationPage(session: session, scope: Self.core(scope), nodeID: stationID)
        guard L19StoryTrail.active(topic: runtime.snapshot?.result.topicID, carol: runtime.isCarol) else { return AnyView(page) }
        return AnyView(page.modifier(L19StationAudio()))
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

    // MARK: 七种题
    //
    // 和站点整页同一个 `PlayAdvancedCoordinator`：同一局、同一份提交记录。对错只在服务器回的 JSON 里。

    func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead> {
        guard let advanced = forkRuntime(scope, stationID: stationID), let runtime = session?.playExperience(for: Self.core(scope)),
              let node = runtime.snapshot?.visibleNodes.first(where: { $0.id == stationID }) else { return .empty }
        // 服务器记着已经结束的，只读那一局，不另开。
        if advanced.state == nil, [.completed, .failed, .timedOut].contains(node.advancedGameState) {
            await advanced.restoreRecorded(sessionID: node.recordedAdvancedSessionID)
        }
        let settled = await advanced.openQuestion()
        guard let state = advanced.state else {
            return advanced.phase == "disabled" || advanced.issue == .unsupported || advanced.issue == .disabled ? .empty : .failed(message: "")
        }
        accept(state, scope: scope)
        guard let (kit, segment) = PlayQuestionKit.current(state), let config = Self.data(segment) else { return .empty }
        if let settled { questionSettled[settled] = config }
        let station = questionStation(scope, stationID)
        var check: PlayQuestionCheckState?
        if PlayQuestionKit.isStepwise(kit, segment), !PlayQuestionKit.complete(kit, state), !stepwiseOff.contains(station) {
            check = await advanced.questionCheckState()
        }
        let canHint: Bool
        if PlayQuestionHint.open(runtime.extras[stationID]) != nil { canHint = true }
        else { canHint = await runtime.helpClient(nodeID: stationID)?.questionHintRow() != nil }
        return .loaded(L19QuestionRead(
            kit: kit,
            config: config,
            title: Self.trimmed(node.question) ?? "",
            stepwise: check?.available ?? false,
            judge: check?.judge.flatMap(Self.data),
            unsettled: advanced.pending != nil || ["unknown", "retryable"].contains(advanced.phase),
            canHint: canHint,
            run: String(state.sessionID),
            secondsLeft: state.remainingSeconds(nowMilliseconds: Int64(Date().timeIntervalSince1970 * 1000))
        ))
    }

    func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply {
        guard let advanced = forkRuntime(scope, stationID: stationID), let runtime = session?.playExperience(for: Self.core(scope)),
              Self.writesGranted(runtime) else { return .unavailable }
        let station = questionStation(scope, stationID)
        switch send.way {
        case .step(let seq, let payload):
            switch await advanced.checkQuestion(seq: seq, payload: payload) {
            case .judge(let judge):
                stepped.insert(station)
                return Self.data(judge).map(L19QuestionReply.judge) ?? .unknown
            case .wait(let seconds): return .wait(seconds: seconds)
            case .refused(let message): return .refused(message)
            case .over(let message): return .over(message)
            case .unknown: return .unknown
            case .unavailable:
                stepwiseOff.insert(station)
                return .unavailable
            }
        case .whole(let action, let payload):
            if let done = questionSettled[send.requestID] { return .config(done) }
            guard let fields = (try? JSONDecoder().decode(PlayWireValue.self, from: payload))?.object else { return .unavailable }
            // 每一站这次启动第一回交：编号可能是上次留下来的，先查回执。
            let first = !questionAsked.contains(station)
            let outcome = await advanced.submitQuestion(kind: send.kit, action: action, payload: fields, key: send.requestID, mayBeSent: first,
                                                          stepped: stepped.contains(station))
            switch outcome {
            case .settled(let state):
                questionAsked.insert(station)
                stepped.remove(station)
                accept(state, scope: scope)
                guard let config = Self.data(PlayQuestionKit.segment(send.kit, state)) else { return .unknown }
                questionSettled[send.requestID] = config
                return .config(config)
            case .refused(let message):
                questionAsked.insert(station)
                return .refused(message)
            case .over(let message): return .over(message)
            case .unknown: return .unknown
            case .unavailable: return .unavailable
            }
        }
    }

    /// 只给不扣东西的：站点直接带下来的那句，或者提示阶梯里免费的、看过的文字。
    func l19QuestionHint(scope: L19PlayScope, stationID: Int) async -> String? {
        guard let runtime = session?.playExperience(for: Self.core(scope)) else { return nil }
        if let text = PlayQuestionHint.open(runtime.extras[stationID]) { return text }
        guard let client = runtime.helpClient(nodeID: stationID), let row = await client.questionHintRow() else { return nil }
        let key = questionStation(scope, stationID) + "|\(row.level)"
        let requestID = hintRequests[key] ?? UUID().uuidString
        hintRequests[key] = requestID
        guard let text = await client.questionHint(row, requestID: requestID) else { return nil }
        hintRequests[key] = nil
        return text
    }

    private func questionStation(_ scope: L19PlayScope, _ stationID: Int) -> String {
        "\(l19AccountKey ?? "-")|\(Self.core(scope).fields.sorted { $0.key < $1.key }.map { $0.key + "=" + $0.value }.joined())|\(stationID)"
    }

    /// 特殊玩法做完了，把结果交给这一局，后面的基础题才过得去；和站点页一样。没做完时什么都不做。
    private func accept(_ state: PlayAdvancedState, scope: L19PlayScope) {
        guard state.readyForBase, let runtime = session?.playExperience(for: Self.core(scope)) else { return }
        try? runtime.acceptAdvanced(state, context: runtime.interactionContext)
    }

    private static func data(_ value: PlayWireValue) -> Data? {
        guard value.object != nil else { return nil }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(value)
    }

    /// One review + journaled submit. An unsettled outcome is re-read from its original receipt, never re-sent.
    private func submit(scope: L19PlayScope, stationID: Int, evidence: PlayCompletionEvidence) async -> L19CommandOutcome {
        guard let runtime = await ready(scope) else { return .unavailable(.notOpen) }
        if let held = held(runtime, scope: scope) { return held }
        if runtime.offlineCached { return .unavailable(.network) }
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
            return .rejected(.server(failed), read: readBack(runtime, scope: scope))
        }
        if runtime.unresolved || runtime.phase == .unknown {
            // U05-03: the reply was lost or not settled. The reload reads the original receipt by its action id.
            await runtime.load()
            if let failed = Self.failure(runtime, stationID: stationID) {
                return .rejected(.server(failed), read: readBack(runtime, scope: scope))
            }
            if runtime.unresolved { return .pending(readBack(runtime, scope: scope)) }
        }
        if case .rejected(_, let message)? = runtime.issue {
            return .rejected(.server(PlayerSafeMessage.display(message) ?? ""), read: readBack(runtime, scope: scope))
        }
        guard let snapshot = runtime.snapshot, let read = readBack(runtime, scope: scope) else { return .pending(nil) }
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
        if runtime.snapshot == nil || runtime.phase != .ready || runtime.offlineCached { await runtime.load() }
        guard runtime.snapshot != nil, Self.writesGranted(runtime) else { return nil }
        return runtime
    }

    /// A journaled command whose outcome is still unknown blocks every new one.
    private func held(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19CommandOutcome? {
        runtime.unresolved ? .pending(readBack(runtime, scope: scope)) : nil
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

    private func readBack(_ runtime: PlayExperienceCoordinator, scope: L19PlayScope) -> L19PlayRead? {
        runtime.snapshot.map { Self.read($0, scope: scope, runtime: runtime, hosts: session?.playKitArtworkHosts ?? []) }
    }

    private static func read(_ snapshot: PlaySnapshot, scope: L19PlayScope, runtime: PlayExperienceCoordinator?, hosts: Set<String> = []) -> L19PlayRead {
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
                chapterID: node.chapterID,
                questionKit: result.mode == 1 ? PlayQuestionKit.name(config: node.advancedConfig) : nil,
                skipped: runtime?.extras[node.id]?.skipped == true || node.completionMode?.uppercased() == "SKIPPED"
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
            narrations: result.chapters.compactMap {
                L19ChapterNarration(id: $0.id, title: Self.trimmed($0.name) ?? "", rawURL: $0.audioURL,
                    followsStoryAudio: L19StoryTrail.active(topic: result.topicID, carol: runtime?.isCarol == true))
            },
            decisions: (snapshot.route?.decisionLog?.entries ?? []).map {
                L19StoryDecision(fromStationID: $0.fromNodeID, toStationID: $0.toNodeID, time: $0.recordedAt?.displayText)
            },
            chapters: PlayLiveChapters.read(snapshot, runtime: runtime, hosts: hosts),
            // 已结束 only when the route says so; any other unplayable state shows the server's own line.
            over: PlayRunRouteNotice.of(snapshot.route) == .ended,
            unavailableNote: PlayRunRouteNotice.timeLine(result),
            // 服务器的名字是大写，画面的是小写。宠物：客户端现在没有「选中的那只」可读，给 nil。
            lookFamily: result.themeFacts.look?.style.lowercased(),
            lookPalette: result.themeFacts.look?.palette?.lowercased()
        )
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

// MARK: - 游玩菜单里的工具卡
//
// 字段从哪来见 `CheinUI/Checks/story/HANDOVER-tools.md`。只用现成的读法：这一局的 `PlaySnapshot`、
// `PlayThemeAuxiliaryReader`（theme/state、history、card）、`JourneyNarrativeCoordinator`（journey/backpack、ending）。
// 没读到的留空，不在手机上算。掷骰局 App 里还没有通道（没有 `RunTransport` 的实现），`run` 一直是 nil。

extension L19GamesLive {
    /// 主题背包那一份里用得上的。
    private struct ThemeTools: Sendable {
        var bag: L19StoryThemeBag?
        var clues: [L19StoryToolsClue] = []
        var sessionID: Int?
        var medals: [String] = []
    }

    func l19StoryTools(scope: L19PlayScope) async -> CheinLoad<L19StoryToolsRead> {
        guard scope.id > 0, let key = toolsKey(scope) else { return .empty }
        // 做完一站以后不接着用做完以前开始的那次。
        let snapshot = session?.playExperience(for: Self.core(scope))?.snapshot
        let route = snapshot?.route?.sessionID
        let ticket = [key, route?.description ?? "-", storySessions[scope]?.id ?? "-",
                      snapshot?.displayedDoneCount?.description ?? "-"].joined(separator: "|")
        if let running = toolsReads[ticket] { return await running.value }
        let task = Task { await self.readStoryTools(scope: scope, key: key) }
        toolsReads[ticket] = task
        let result = await task.value
        if toolsReads[ticket] == task { toolsReads[ticket] = nil }
        return result
    }

    /// 只有主题自己的东西能动。掷骰局的没有通道；恢复球和开关不归这里。
    func l19StoryToolsAct(scope: L19PlayScope, act: L19StoryToolsAct) async -> L19StoryToolsReply {
        let operation: PlayThemeBackpackOperation, source: L19StoryThing.Source
        switch act {
        case .use(let one): operation = .use; source = one
        case .drop(let one): operation = .discard; source = one
        case .take(let one): operation = .receive; source = one
        case .recover, .reload, .set: return .unavailable
        }
        guard case .theme(let contentID) = source, let key = toolsKey(scope),
              let topicID = session?.playExperience(for: Self.core(scope))?.snapshot?.result.topicID,
              let actions = themeActions(scope, topicID: topicID) else { return .unavailable }
        let reply = await Self.send(operation, contentID: contentID, through: actions)
        // 写以前开始的那次读是旧的，不能接着用。
        toolsReads = [:]
        return toolsKey(scope) == key ? reply : .unknown
    }

    // MARK: 读

    /// 账号、登录的那一次、哪一局。变了，等回来的东西就不认。
    private func toolsKey(_ scope: L19PlayScope) -> String? {
        guard let session, let account = l19AccountKey else { return nil }
        switch scope {
        case .activity(let id): return "\(account)|\(session.sessionRevision)|activity|\(id)"
        case .topic(let id): return "\(account)|\(session.sessionRevision)|topic|\(id)"
        }
    }

    nonisolated static func storyJSON(_ raw: PlayWireValue) -> L19StoryJSON {
        guard let data = try? JSONEncoder().encode(raw),
              let value = try? JSONDecoder().decode(L19StoryJSON.self, from: data) else { return .null }
        return value
    }

    private func readStoryTools(scope: L19PlayScope, key: String) async -> CheinLoad<L19StoryToolsRead> {
        guard let session else { return .empty }
        let runtime = session.playExperience(for: Self.core(scope))
        guard let snapshot = await toolsSnapshot(scope, runtime: runtime), toolsKey(scope) == key else { return .failed(message: "") }
        // 这两样和 `snapshot` 是同一次读到的，趁还没等别的先拿下来。
        let extras = runtime?.extras ?? [:]
        let hosts = session.playKitArtworkHosts
        let carol = !L19StoryTrail.active(topic: snapshot.result.topicID, carol: runtime?.isCarol == true)
        let cast = runtime?.castPayload["castConfig"] ?? .null
        let roster = carol ? [] : L19StoryToolsPerson.roster(from: Self.storyJSON(cast)) {
            PlayKitCameraAssets.approvedURL($0, hosts: hosts)
        }
        let play = Self.read(snapshot, scope: scope, runtime: runtime, hosts: hosts)
        let topicID = snapshot.result.topicID ?? 0
        let over = snapshot.availability == .completed

        async let themeRead = themeTools(scope, topicID: topicID, key: key, over: over)
        async let pastRead = pastRuns(scope, topicID: topicID)
        async let claimedRead = claimedStations(scope, topicID: topicID)
        async let endingRead = endingTitle(scope, topicID: topicID, over: over)
        let (theme, past, claimed, ending) = await (themeRead, pastRead, claimedRead, endingRead)
        guard toolsKey(scope) == key else { return .failed(message: "") }

        var covers: [String: URL] = [:]
        for chapter in play.chapters { if let url = chapter.pictureURL { covers[String(chapter.id)] = url } }
        let route = snapshot.route?.sessionID
        guard runtime == nil || runtime?.snapshot == snapshot else { return .failed(message: "") }
        let current = play.stations.first { !$0.done && !$0.skipped }?.chapterID
        let opened = play.chapters.filter(\.open)
        var read = L19StoryToolsRead(
            scope: key,
            topic: play.title,
            stops: Self.toolsStops(play, snapshot: snapshot, extras: extras, claimed: claimed),
            chapterID: opened.first { $0.id == current }?.id.description ?? opened.last?.id.description,
            bag: theme.bag,
            clues: theme.clues,
            ending: ending,
            medals: theme.medals,
            past: past.filter { $0.sessionID != theme.sessionID }.map { Self.toolsPast($0, topic: play.title) },
            covers: covers,
            people: roster
        )
        read.isCarol = carol
        if !carol {
            let enabled = UserDefaults.standard.object(forKey: L19WalkingVoice.preference) as? Bool ?? true
            read.settings = [.init(.voice, isOn: enabled)]
        }
        if let dice = storySessions[scope], dice.key == key, dice.route == route {
            read.sessionID = dice.id
        } else {
            read.sessionID = (route ?? theme.sessionID).map(String.init)
        }
        read.completedChapters = Set(opened.compactMap { chapter in
            let stops = play.stations.filter { $0.chapterID == chapter.id && !$0.skipped }
            return !stops.isEmpty && stops.allSatisfy(\.done) ? String(chapter.id) : nil
        })
        let nodes = Dictionary(uniqueKeysWithValues: snapshot.visibleNodes.map { ($0.id, $0) })
        for (stop, station) in zip(read.stops, play.stations) {
            let extra = extras[station.id]
            if !carol, let node = nodes[station.id], !snapshot.isLocked(node),
               let source = extra?.roadPickup, source["from"].text != "mid",
               let id = source["id"].text ?? source["id"].integer.map(String.init), let name = source["name"].text {
                read.roadPickups[stop.id] = .init(id: id, name: name)
            }
            read.tripNodes[stop.id] = L19TripNode(usedHints: extra?.hintRecord, skipped: station.skipped,
                                                completionMode: nodes[station.id]?.completionMode, doneAt: extra?.doneAt)
        }
        return .loaded(read)
    }

    /// 页面手上那一份就是最新的，不重读：`load()` 会先把画面清空。还没有才去读。
    private func toolsSnapshot(_ scope: L19PlayScope, runtime: PlayExperienceCoordinator?) async -> PlaySnapshot? {
        if let runtime {
            // 页面正在读，等它，不抢。
            for _ in 0..<50 where runtime.snapshot == nil && runtime.phase == .loading {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            if runtime.snapshot == nil, runtime.phase != .loading { await runtime.load() }
            return runtime.snapshot
        }
        return try? await session?.playReader(for: Self.core(scope)).playSession()
    }

    /// `theme/state`：背包、线索；走完了再读这一局的 `theme/card` 拿勋章。没开背包的主题问过一次就不再问。
    private func themeTools(_ scope: L19PlayScope, topicID: Int, key: String, over: Bool) async -> ThemeTools {
        let bagless = key + "|\(topicID)"
        guard topicID > 0, !toolsBagless.contains(bagless),
              let reader = session?.playThemeAuxiliary(scope: Self.core(scope), topicID: topicID) else { return ThemeTools() }
        let raw: PlayWireValue, facts: PlayThemeBackpackActionFacts?
        if let actions = themeActions(scope, topicID: topicID) {
            actions.activate()
            await actions.refresh()
            guard actions.isCurrent, let current = actions.facts else { return ThemeTools() }
            raw = current.raw; facts = current
        } else {
            guard let state = try? await reader.state() else { return ThemeTools() }
            raw = state; facts = nil
        }
        guard let backpack = try? PlayThemeBackpack(raw) else { return ThemeTools() }
        guard raw["inventoryEnabled"].bool == true || backpack.isTeam else {
            if raw["inventoryEnabled"].bool == false { toolsBagless.insert(bagless) }
            return ThemeTools()
        }
        var tools = ThemeTools(bag: Self.toolsBag(backpack, facts: facts), clues: backpack.clues.map(Self.toolsClue), sessionID: backpack.sessionID)
        if over, backpack.hasResult, let run = backpack.sessionID {
            // 队伍的结果跟着这一份来，和 `PlayThemeRecordsCoordinator.openCard` 一样。
            let card: PlayWireValue?
            if backpack.isTeam { card = raw["resultCard"].object == nil ? nil : raw["resultCard"] }
            else { card = try? await reader.card(sessionID: run) }
            if let card { tools.medals = PlayThemeResultCard(card, sessionID: run, view: raw).medals.filter { $0.quantity > 0 }.map(\.name) }
        }
        return tools
    }

    private func pastRuns(_ scope: L19PlayScope, topicID: Int) async -> [PlayThemeHistoryRow] {
        guard topicID > 0, let reader = session?.playThemeAuxiliary(scope: Self.core(scope), topicID: topicID),
              let rows = try? await reader.history(topicID: topicID, beforeSessionID: nil) else { return [] }
        // 没有结果的还在玩，不算以前的。
        return rows.compactMap { PlayThemeHistoryRow($0) }.filter(\.hasCard)
    }

    /// 奖励已经领走的站，服务器的站点编号。
    private func claimedStations(_ scope: L19PlayScope, topicID: Int) async -> Set<Int> {
        guard case .backpack(let items)? = await narrative(scope, topicID: topicID, query: .backpack) else { return [] }
        return Set(items.filter { $0.status == "claimed" }.map(\.id))
    }

    /// `play/ending` 只有正文，没有名字；名字在 `journey/ending`。没走完不问。
    private func endingTitle(_ scope: L19PlayScope, topicID: Int, over: Bool) async -> String? {
        guard over, case .ending(let ending)? = await narrative(scope, topicID: topicID, query: .ending) else { return nil }
        return Self.trimmed(ending.title)
    }

    private func narrative(_ scope: L19PlayScope, topicID: Int, query: JourneyNarrativeQuery) async -> JourneyNarrativeDocument? {
        guard topicID > 0, let model = session?.journeyNarrative(scope: Self.core(scope), topicID: topicID, query: query), model.available else { return nil }
        await model.load()
        return model.document
    }

    // MARK: 写

    /// 背包写入的协调器。现在的 App 没有装：`AppSession` 只给了读，也没有 `PlayThemeBackpackTransport` 的实现，
    /// 所以是 nil，`.use/.drop/.take` 回「做不了」。那边装上以后这里不用改。
    private func themeActions(_ scope: L19PlayScope, topicID: Int) -> PlayThemeBackpackActions? {
        guard let session else { return nil }
        return toolsAuxiliary.models(revision: session.sessionRevision, scope: Self.core(scope), topicID: topicID,
                                     provider: session.playThemeAuxiliaryProvider).backpack?.actions
    }

    /// 玩家按一次，最多发一次。上一次还没有结果时：按的是同一件，用它自己的编号问清楚；别的一律不发。
    private static func send(_ operation: PlayThemeBackpackOperation, contentID: String, through actions: PlayThemeBackpackActions) async -> L19StoryToolsReply {
        actions.activate()
        await actions.refresh()
        if let pending = actions.pendingCommand {
            guard pending.operation == operation, pending.contentId == contentID, actions.canRecover else { return .unknown }
            await actions.recover()
            return actions.isCurrent && actions.pendingCommand == nil ? .done(nil) : .unknown
        }
        if case .failed(let message) = actions.phase { return toolsRefusal(message) }
        guard actions.canStart, (try? actions.begin(operation, contentID: contentID)) != nil else { return .unavailable }
        await actions.confirm()
        if actions.lastConfirmedOperation == operation { return .done(nil) }
        if actions.pendingCommand != nil { return .unknown }
        switch actions.phase {
        case .failed(let message): return toolsRefusal(message)
        case .unavailable, .storageUnavailable: return .unavailable
        default: return .unknown
        }
    }

    private static func toolsRefusal(_ message: String?) -> L19StoryToolsReply {
        trimmed(message).map(L19StoryToolsReply.refused) ?? .unavailable
    }

    // MARK: 换算

    /// 顺序和编号同 `L19PlayRead.stations`：从 1 数。
    private static func toolsStops(_ play: L19PlayRead, snapshot: PlaySnapshot, extras: [Int: PlayNodeExtras], claimed: Set<Int>) -> [L19StoryToolsStop] {
        var photos: [Int: URL] = [:]
        for photo in PlayRunKeepsakes.photos(in: snapshot) {
            if let url = URL(string: photo.url), url.scheme?.lowercased() == "https", url.host?.isEmpty == false { photos[photo.id] = url }
        }
        var scores: [Int: Int] = [:]
        for node in snapshot.visibleNodes where snapshot.isDone(node) {
            // 每站 0…100，同 `PlayPuzzleSummary`。
            if let score = node.puzzleScore { scores[node.id] = min(max(score, 0), 100) }
        }
        let openChapters = Set(play.chapters.filter(\.open).map(\.id))
        return play.stations.enumerated().map { (pair: (offset: Int, element: L19PlayStation)) -> L19StoryToolsStop in
            let station = pair.element
            // 缺字段不能当作空数组，是否计分与服务端是否记录是两件事。
            let extra = extras[station.id]
            let hints: [String]? = extra?.hintRecord
            return L19StoryToolsStop(
                id: pair.offset + 1,
                name: station.name,
                chapterID: station.chapterID.flatMap { openChapters.contains($0) ? String($0) : nil } ?? "",
                done: station.done,
                pass: station.done ? trimmed(station.passed) : nil,
                photo: photos[station.id],
                hints: hints,
                score: scores[station.id],
                claimed: claimed.contains(station.id)
            )
        }
    }

    /// 没有写入通道（`facts` 是 nil）时，「使用」「丢掉」不出现。
    private static func toolsBag(_ bag: PlayThemeBackpack, facts: PlayThemeBackpackActionFacts?) -> L19StoryThemeBag {
        func allows(_ operation: PlayThemeBackpackOperation, _ id: String) -> Bool {
            facts?.allows(operation, contentID: id, completedReceiveAccepted: false) ?? false
        }
        return L19StoryThemeBag(
            values: bag.values.map { L19StoryThemeBag.Value(id: $0.key, name: toolsName($0.name), value: $0.value, max: $0.max) },
            items: bag.items.map { item in
                L19StoryThing(source: .theme(item.id), name: toolsName(item.name), effect: toolsEffect(item.effect), count: item.quantity ?? 1,
                              slots: item.slotCost ?? 1, canUse: allows(.use, item.id), canDrop: allows(.discard, item.id))
            },
            pending: bag.pending.map { row in
                L19StoryThing(source: .theme(row.id), name: row.name ?? appLocalized("playx.backpack.pendingReward", locale: .current),
                              count: row.quantity ?? 1, slots: row.slots ?? 1, waiting: true)
            },
            used: bag.used,
            capacity: bag.capacity
        )
    }

    private static func toolsEffect(_ effect: PlayThemeBackpack.Item.Effect) -> L19StoryThing.Effect {
        switch effect {
        case .stat(let name, let delta): return .text(toolsName(name) + (delta > 0 ? " +\(delta)" : " \(delta)"))
        case .text(let text): return .text(text)
        case .carried: return .none
        }
    }

    /// 服务器没给名字的，用背包页同一套字。
    private static func toolsName(_ name: PlayThemeBackpack.ValueName) -> String {
        switch name {
        case .server(let text): return text
        case .hp: return appLocalized("playx.themeRecords.hp", locale: .current)
        case .luck: return appLocalized("playx.themeRecords.luck", locale: .current)
        case .actions: return appLocalized("playx.themeRecords.actions", locale: .current)
        case .genericNumber: return appLocalized("playx.backpack.genericNumber", locale: .current)
        case .genericSupply: return appLocalized("playx.backpack.genericSupply", locale: .current)
        }
    }

    private static func toolsClue(_ clue: PlayThemeBackpack.Clue) -> L19StoryToolsClue {
        let blocks = clue.blocks.compactMap(\.text).joined(separator: "\n")
        return L19StoryToolsClue(id: clue.id, name: clue.name, text: clue.content ?? trimmed(blocks), from: clue.blocks.compactMap(\.source).first)
    }

    private static func toolsPast(_ row: PlayThemeHistoryRow, topic: String) -> L19StoryToolsPast {
        var title = row.sceneName
        if title == nil, case .titled(let text) = row.outcome { title = text }
        // 日期按手机的时区，同「我的游玩记录」。
        let date = row.endedAt.map { LocaleDisplay.day($0, locale: .current, timeZone: CheinZone.fixed(CheinZone.player)) }
        return L19StoryToolsPast(id: row.sessionID, title: title ?? topic, date: date, summary: row.summary)
    }
}

// MARK: - 掷骰一局
//
// 请求和回应都不看，原样进出：怎么算、怎么读在 `SRCore`。

extension L19GamesLive {
    func l19RunState(scope: L19PlayScope, request: L19RunRequest) async -> Data? { await runCall(scope, request) }
    func l19RunSend(scope: L19PlayScope, request: L19RunRequest) async -> Data? { await runCall(scope, request) }

    private func runCall(_ scope: L19PlayScope, _ request: L19RunRequest) async -> Data? {
        guard let session, let key = toolsKey(scope), let token = session.token, AuthRequestBuilder.isValidToken(token),
              let base = session.regionalConfiguration?.apiConfiguration?.baseURL else { return nil }
        var form = request.form
        if form["topicId"]?.isEmpty != false {
            if let id = session.playExperience(for: Self.core(scope))?.snapshot?.result.topicID { runTopics[scope] = id }
            guard let id = runTopics[scope] else { return nil }
            form["topicId"] = String(id)
        }
        let url = base.appendingPathComponent(String(request.path.drop { $0 == "/" }))
        let call: URLRequest
        switch request.method {
        case .get:
            guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            parts.queryItems = form.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            guard let full = parts.url else { return nil }
            var get = URLRequest(url: full)
            get.httpMethod = "GET"; get.timeoutInterval = 20; get.cachePolicy = .reloadIgnoringLocalCacheData
            get.setValue(token, forHTTPHeaderField: "Authorization"); get.setValue("application/json", forHTTPHeaderField: "Accept")
            call = get
        case .post:
            guard let post = try? AuthRequestBuilder.makeFormRequest(url: url, fields: form, token: token) else { return nil }
            call = post
        }
        guard let (body, _) = try? await session.runtimeHTTPTransport.send(call), toolsKey(scope) == key else { return nil }
        return body
    }

    /// 定位用游玩页同一条前台流（`PlaySessionLocationHold` 的条件：已经授权才拿）；页面走了就放掉。
    func l19StopFinder(scope: L19PlayScope) -> L19StopFinder? {
        guard let account = l19AccountKey else { return nil }
        let heading = PlayHUDHeadingSource(), tracker = SessionBackgroundLocationTracker.shared, hold = "play:story:" + account
        // 重读时快照会先清空，留着上一份，距离才不闪。
        var last: PlaySnapshot?
        var finder = L19StopFinder(
            start: { [weak self] in
                heading.start()
                guard SessionBackgroundLocationTracker.locationAlreadyAuthorized else { return }
                _ = tracker.ledger.acquire(hold, foregroundOnly: true, isCurrent: { self?.l19AccountKey == account })
            },
            stop: { heading.stop(); tracker.ledger.release(hold) },
            read: { [weak self] stationID in
                last = self?.session?.playExperience(for: Self.core(scope))?.snapshot ?? last
                guard let snapshot = last, let node = snapshot.visibleNodes.first(where: { $0.id == stationID }),
                      let latitude = node.latitude, let longitude = node.longitude, latitude.isFinite, longitude.isFinite else { return nil }
                let fix = tracker.freshFix(maxAge: 10), here = PlayHUDReading.gcj02(fix)
                let next = PlayHUDReading.nextStop(node: node, snapshot: snapshot, elapsedSeconds: 0, heading: heading.heading, fix: fix)
                return L19StopSpot(meters: next.distanceMeters.map { Int($0.rounded()) }, bearing: next.arrowDegrees, latitude: latitude, longitude: longitude,
                                   player: here.map { .init(latitude: $0.latitude, longitude: $0.longitude) }, heading: heading.heading)
            })
        finder.rememberSession = { [weak self] id in
            guard let self, self.l19AccountKey == account, let key = self.toolsKey(scope) else { return }
            let route = self.session?.playExperience(for: Self.core(scope))?.snapshot?.route?.sessionID
            self.storySessions[scope] = id.map { (key, route, $0) }
        }
        var cached: L19StoryFacts?
        var previous: PlaySnapshot?
        finder.facts = { [weak self] in
            guard let self, self.l19AccountKey == account else { return L19StoryFacts() }
            guard let runtime = self.session?.playExperience(for: Self.core(scope)), let snapshot = runtime.snapshot else {
                return cached ?? L19StoryFacts()
            }
            if let cached, previous == snapshot { return cached }
            previous = snapshot
            let details = Self.storyFacts(snapshot, runtime: runtime)
            cached = details
            return details
        }
        finder.audioPreference = { [weak self] in
            guard let self, self.l19AccountKey == account,
                  let member = self.session?.playExperience(for: Self.core(scope))?.soundMember else { return nil }
            return PlaySoundPreferences.read(member: member).voiceOn
        }
        finder.setAudio = { [weak self] enabled in
            guard let self, self.l19AccountKey == account,
                  let member = self.session?.playExperience(for: Self.core(scope))?.soundMember else { return }
            let sound = PlaySoundSettings.shared
            sound.sync(member: member)
            sound.setVoice(enabled)
        }
        var engine: CorridorVoiceEngine?
        var owner: String?
        var holdUntil = 0.0
        finder.walkingVoice = { [weak self] target, busy in
            guard let self, self.l19AccountKey == account, let session = self.session,
                  let runtime = session.playExperience(for: Self.core(scope)),
                  let snapshot = runtime.snapshot, snapshot.availability == .active,
                  L19StoryTrail.active(topic: snapshot.result.topicID, carol: runtime.isCarol),
                  snapshot.result.runStartMode != .desk, !runtime.walkingBeats.isEmpty,
                  let id = snapshot.route?.sessionID, id > 0, let key = self.toolsKey(scope),
                  let location = tracker.freshFix(maxAge: 10), let point = PlayHUDReading.gcj02(location) else { return nil }
            let storage = "l19.walk.\(key).\(id)"
            if owner != storage || engine?.beats != runtime.walkingBeats {
                engine = CorridorVoiceEngine(beats: runtime.walkingBeats,
                    fired: Set(UserDefaults.standard.stringArray(forKey: storage) ?? []))
                owner = storage
                holdUntil = 0
            }
            let now = ProcessInfo.processInfo.systemUptime
            let nodes = snapshot.visibleNodes
            let done = Set(nodes.filter { snapshot.isDone($0) }.map { String($0.id) })
            let fix = CorridorFix(latitude: point.latitude, longitude: point.longitude,
                heading: location.course >= 0 ? location.course : heading.heading,
                accuracy: location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil,
                progress: nodes.isEmpty ? nil : Double(done.count) / Double(nodes.count),
                now: now, targetNodeID: target.map(String.init) ?? "", doneNodeIDs: done, busy: busy || now < holdUntil)
            guard let hit = engine?.update(fix), let engine else { return nil }
            UserDefaults.standard.set(Array(engine.firedIDs), forKey: storage)
            let voice = L19WalkingVoice(occurrence: UUID().uuidString, text: hit.text,
                speaker: hit.beat.speaker, castId: hit.beat.castID,
                approvedURL: PlayKitCameraAssets.approvedURL(hit.beat.audioURL, hosts: session.playKitArtworkHosts),
                aiVoice: hit.beat.aiVoice)
            holdUntil = now + voice.duration
            return voice
        }
        return finder
    }

    private static func storyFacts(_ snapshot: PlaySnapshot, runtime: PlayExperienceCoordinator) -> L19StoryFacts {
        var result = L19StoryFacts(session: snapshot.route?.sessionID.map(String.init), carol: !L19StoryTrail.active(
            topic: snapshot.result.topicID, carol: runtime.isCarol),
                                   mode: snapshot.result.runStartMode?.rawValue)
        for node in snapshot.visibleNodes {
            let block = node.chapterID.flatMap { runtime.chapterStories[$0] }?.blocks.first {
                $0["type"].text == "node" && $0["nodeId"].tolerantInteger == node.id
            }
            let required = block?["locationRequired"].bool ?? runtime.extras[node.id]?.locationRequired
            result.stops[node.id] = .init(hidden: node.addressHidden == true, method: node.validationMethod, required: required)
        }
        return result
    }
}

private struct L19StationAudio: ViewModifier {
    @AppStorage(L19WalkingVoice.preference) private var enabled = true
    func body(content: Content) -> some View {
        content.environment(\.stationAudioEnabled, enabled)
    }
}
