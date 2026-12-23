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

    /// 七种题：这次启动里问过服务器的站（账号｜局｜站）；逐项判用不了的站；逐项判过的站；交过、已有结果的编号；要到一半的提示的编号。都只在内存里。
    private var questionAsked: Set<String> = []
    private var stepwiseOff: Set<String> = []
    private var stepped: Set<String> = []
    private var questionSettled: [String: Data] = [:]
    private var hintRequests: [String: String] = [:]
    /// `L19GamesUsage` 只认得它自己写过的方法，七种题的三个从这里找到主机。
    fileprivate private(set) static weak var current: L19GamesLive?

    init(session: AppSession) {
        self.session = session
        Self.current = self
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
        guard runtime.canManageRun, runtime.clock.phase == .running else { return true }
        await runtime.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Int64(Date().timeIntervalSince1970 * 1000))
        return !runtime.remoteRunSaveFailed
    }

    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        guard let session, scope.id > 0 else { return .empty }
        let core = Self.core(scope)
        if let runtime = session.playExperience(for: core) {
            await runtime.load()
            if let snapshot = runtime.snapshot {
                return .loaded(Self.read(snapshot, scope: scope, runtime: runtime)
                    .markingForks(ended: endedForks[scope] ?? [], open: openForks[scope] ?? []))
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
        return await Self.forkOutcome(advanced, sent: advanced.pending == nil && advanced.phase == "ready")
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
        if case .rejected(_, let message)? = advanced.issue { refusal = trimmed(message) ?? "" }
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
            run: String(state.sessionID)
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
                lockReason: Self.trimmed(snapshot.lockReason(node)),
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
                questionKit: result.mode == 1 ? PlayQuestionKit.name(config: node.advancedConfig) : nil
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
            submission: runtime.flatMap(Self.submission),
            retryAllowed: runtime?.canRetryExactBranch ?? false,
            contentVersion: runtime?.contentVersion,
            narrations: result.chapters.compactMap { L19ChapterNarration(id: $0.id, title: Self.trimmed($0.name) ?? "", rawURL: $0.audioURL) },
            decisions: (snapshot.route?.decisionLog?.entries ?? []).map {
                L19StoryDecision(fromStationID: $0.fromNodeID, toStationID: $0.toNodeID, time: $0.recordedAt?.displayText)
            },
            chapters: chapters(snapshot),
            // 服务器的名字是大写，画面的是小写。宠物：客户端现在没有「选中的那只」可读，给 nil。
            lookFamily: result.themeFacts.look?.style.lowercased(),
            lookPalette: result.themeFacts.look?.palette?.lowercased()
        )
    }

    /// ui-1 play-chapter: the run's chapters in server order. A chapter is open by the app's one rule
    /// (`ChapterArrivalLock`, FE-STORY 7.14): a stop of that chapter was reached (visited, arrived or done) and the
    /// server has not locked it; a missing `chapterLocked` with no stop reached stays locked. Locked chapters keep only
    /// their number and the server's title (`L19PlayChapter` drops the rest).
    static func chapters(_ snapshot: PlaySnapshot) -> [L19PlayChapter] {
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
                text: chapter.description,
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
    /// sensor tasks have their own task page. Free explore (mode 2) is merchant scan, photo and verify, which the
    /// L19 answer sheet cannot submit, so every free-explore station opens the full station page. Any other task the
    /// L19 sheet cannot finish also opens that page so the player is never left on a banner with no action.
    static func needsStationPage(_ node: PlayNode, task: PlayNodeTask, mode: Int?) -> Bool {
        if mode == 2 { return true }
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

/// `L19GamesUsage`（`App/CheinUsageLive.swift`）把每个方法逐个转给主机，没写的会落到协议的默认值「没有」。
/// 七种题的三个在这里转；那边补上以后把这一段删掉。
extension L19GamesUsage {
    func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead> {
        await L19GamesLive.current?.l19Question(scope: scope, stationID: stationID) ?? .empty
    }
    func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply {
        await L19GamesLive.current?.l19SubmitQuestion(scope: scope, stationID: stationID, send: send) ?? .unavailable
    }
    func l19QuestionHint(scope: L19PlayScope, stationID: Int) async -> String? {
        await L19GamesLive.current?.l19QuestionHint(scope: scope, stationID: stationID)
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
        CheinData.register(L19TeamPanelData.self, L19TeamPanelLive(session: session))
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
