import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - Orient score (subpackageMember/orient-score)
// Shows the player's own round score, per-dimension rows, settlement, ledger timeline and
// appeal/dispute status. Appeal and dispute are offered only when the reports grant supplies a
// submitter. PLY-25-2: sync and settle follow the MP (`OrientScoreSettlementControls.swift`).
// Purchase and payout are not offered here. An unknown write stays an em dash.

/// Mini-program `failure()` plus the local signed-out title. `missingRound` is the empty state
/// 「没有可查看的本人对局」, not an error card.
enum OrientScoreReadIssue: Equatable {
    case signIn
    case ownAccount
    case disabled
    case badEntry
    case missingRound
    case offline
}

@available(macOS 14.0, *)
@MainActor final class OrientScoreModel: ObservableObject {
    @Published private(set) var state: OrientScoreLoadState = .loading
    @Published private(set) var loadedScore: OrientSessionScore?
    /// The player's own current rounds when there is more than one and none is chosen (mini-program chooser).
    @Published private(set) var choices: [OrientSessionView]?
    /// True only when this device has no signed-in owner (mini-program title 「请登录本人账号查看对局」).
    /// A server 401/403 is `readIssue == .ownAccount` (「请使用本人账号查看对局」), not this flag.
    @Published private(set) var needsSignIn = false
    /// Which mini-program failure title the error card paints. Ignored while loading or ready.
    @Published private(set) var readIssue: OrientScoreReadIssue = .offline
    /// More than one round was listed, so 「选择其他对局」 is offered on a loaded score.
    @Published private(set) var canChooseOther = false
    /// A later read got no answer: the score read before stays on the page, with one line above it.
    @Published private(set) var rereadFailed = false
    /// Returns the chosen round's score, the rounds to choose from, or nothing.
    private let loader: (Int?) async throws -> OrientScoreLoad
    private var chosenSessionID: Int?
    private var generation = 0

    init(loader: @escaping () async throws -> OrientSessionScore?) {
        self.loader = { _ in try await loader().map(OrientScoreLoad.score) ?? .none }
    }

    /// PLY-25-1: several current rounds become a choice instead of a false empty.
    /// `initialSessionID` is the mini-program `sessionId` query: it skips the chooser when the server lists that round.
    init(rounds: @escaping (Int?) async throws -> OrientScoreLoad, initialSessionID: Int? = nil) {
        self.loader = rounds
        self.chosenSessionID = initialSessionID
    }

    func choose(_ sessionID: Int) async {
        chosenSessionID = sessionID
        canChooseOther = true
        await load()
    }

    func chooseAnother() async {
        chosenSessionID = nil
        await load()
    }

    /// `OrientScorePage` over the same state: capability present, so nothing here is hidden. Unknown numbers are an em dash.
    var page: OrientScorePage {
        switch state {
        case .loading: return .bind(clientCapabilityPresent: true, loading: true)
        case .empty: return .bind(clientCapabilityPresent: true, roundPresent: false)
        case .failed: return .bind(clientCapabilityPresent: true, failed: true)
        case .ready: return OrientScorePage(clientCapabilityPresent: true, serverFactPresent: true, phase: readyFacts.map { OrientScorePage.Phase.ready($0) } ?? .unknown)
        }
    }
    private var readyFacts: OrientScorePage.Facts?

    func load() async {
        generation += 1
        let stamp = generation
        state = .loading
        loadedScore = nil
        choices = nil
        needsSignIn = false
        readIssue = .offline
        rereadFailed = false
        do {
            let result = try await loader(chosenSessionID)
            guard stamp == generation else { return }
            show(result)
        } catch is CancellationError {
            return
        } catch {
            guard stamp == generation else { return }
            show(error)
        }
    }

    /// Reads the round on the page again without taking it away: 刷新计分, a pull, the way back, and after a sent
    /// sync, settlement or appeal. Without an answer the score stays; a refusal by the server replaces it.
    func refresh() async {
        guard loadedScore != nil, case .ready = state else { await load(); return }
        generation += 1
        let stamp = generation
        do {
            let result = try await loader(chosenSessionID)
            guard stamp == generation else { return }
            rereadFailed = false
            show(result)
        } catch is CancellationError {
            return
        } catch {
            guard stamp == generation, (error as? URLError)?.code != .cancelled else { return }
            if Self.readIssue(for: error) == .offline { rereadFailed = true } else { rereadFailed = false; show(error) }
        }
    }

    private func show(_ result: OrientScoreLoad) {
        switch result {
        case .score(let score):
            loadedScore = score
            readyFacts = OrientScorePage.facts(from: score)
            state = .ready(OrientScorePresentation.summary(from: score))
        case .choose(let rounds):
            chosenSessionID = nil
            canChooseOther = true
            choices = rounds
            loadedScore = nil
            readyFacts = nil
            state = .empty
        case .none:
            loadedScore = nil
            readyFacts = nil
            state = .empty
        }
    }

    private func show(_ error: Error) {
        let issue = Self.readIssue(for: error)
        readIssue = issue
        needsSignIn = issue == .signIn
        loadedScore = nil
        if issue == .missingRound {
            readyFacts = nil
            state = .empty
        } else {
            state = OrientScorePresentation.failure(for: error)
        }
    }

    /// `orient-score-view.js` `failure`, in the same order. No token is the page's own signed-out title,
    /// which the mini-program sets before the request. Every other refusal uses the server title.
    static func readIssue(for error: Error) -> OrientScoreReadIssue {
        if error as? APIError == .unauthorized { return .signIn }
        guard let failure = error as? OrientSessionFailure else { return .offline }
        let code = failure.errorCode ?? failure.err
        if ["ORIENT_SCORING_DISABLED", "ORIENT_SESSION_DISABLED", "ORIENT_SCORING_NOT_APPLICABLE", "ORIENT_PRODUCT_TYPE_UNSUPPORTED"].contains(code ?? "") {
            return .disabled
        }
        if failure.httpStatus == 401 || failure.httpStatus == 403
            || failure.code == 401 || failure.code == 403 || failure.code == 2
            || code == "ORIENT_LOGIN_REQUIRED" || failure.message == AccessGateDecision.noPrincipalMarker {
            return .ownAccount
        }
        if code == "ORIENT_BAD_REQUEST" { return .badEntry }
        if code == "ORIENT_SESSION_NOT_FOUND" || code == "ORIENT_NOT_FOUND" { return .missingRound }
        return .offline
    }
}

@available(macOS 14.0, *)
@MainActor struct OrientScoreView: View {
    @StateObject private var model: OrientScoreModel
    @Environment(\.orientScoreSession) private var orientScoreSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.scenePhase) private var scenePhase
    /// PLY-25-2: lives above the ready content so a pending write survives a reload.
    @StateObject private var settlement = OrientScoreSettlementModel()

    init(model: OrientScoreModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        // vf-member (12-11): MP orient-score/index.wxss .orient-score — a flat column of `score-card`s (gap var(--cy-space-4),
        // side padding var(--cy-page-x), bottom var(--cy-space-6) + safe area) on the flat page black, not an inset List.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                content
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x8)
        }
        // N-ORIENT (r10): MP subpackageMember/orient-score is a normal member page (`theme-dark`), not a game stage.
        .cyDomainScreen(.player)
        .cyPlainPlayer()
        .cyPushedChrome(domain: .player)
        // vf-member: MP cy-page-title 本局计分 is the large left title under the bare cy-nav-bar.
        .cyLargePageTitle("orientScore.title")
        .task {
            let reader = model, writes = settlement, session = orientScoreSession
            settlement.reload = { @MainActor [weak reader, weak writes, weak session] in
                guard let reader else { return }
                await reader.refresh()
                // An unchanged score fires no `onChange`; a pending write is still looked up after each read.
                writes?.attach(session: session, score: reader.loadedScore)
            }
            await reread()
        }
        .cyRefreshable { await reread() }
        // MP `onShow`: the answer to an appeal is on the page when the player comes back to the app.
        .onChange(of: scenePhase) { old, _ in
            if old == .background, !settlement.busy { Task { await reread() } }
        }
        .onChange(of: model.loadedScore) { _, score in
            settlement.attach(session: orientScoreSession, score: score)
        }
    }

    private func reread() async { await settlement.reload() }

    @ViewBuilder private var content: some View {
        switch model.page.phase {
        case .loading?, nil:
            // k60 #129 (P42): the score list's own row skeleton, not a spinner. The label is the MP title 计分加载中.
            CYSkeleton(variant: .row, label: "orientScore.loading")
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("orientScore.loading")
        case .empty?:
            if let rounds = model.choices, !rounds.isEmpty {
                OrientScoreRoundChooser(rounds: rounds) { id in Task { await model.choose(id) } }
            } else {
                // MP cy-empty title 没有可查看的本人对局, CTA 重新读取. No second sentence.
                CYEmptyState(systemImage: "tray", "orientScore.empty.title",
                             messageIdentifier: "orientScore.empty",
                             actionTitle: "pp10.orientScore.reread", actionIdentifier: "orientScore.empty.retry") {
                    Task { await model.load() }
                }
            }
        case .error?:
            readFailure
        case .unknown?:
            // No mini-program state paints this. The unknown fact stays an em dash; the button is 重新读取.
            CYEmptyState(systemImage: "questionmark.circle", "orientScore.page.offline", tableName: "OrphanMounts",
                         detailVerbatim: OrientScorePage.unknownDisplay,
                         messageIdentifier: "orientScore.unknown", actionTitle: "orientScore.page.reread",
                         actionIdentifier: "orientScore.retry") { Task { await model.load() } }
        case .ready(let facts)?:
            if case .ready(let summary) = model.state {
                if model.rereadFailed {
                    CYSectionFailure {
                        Text("orientScore.page.offline", tableName: "OrphanMounts")
                    } actions: {
                        Button { Task { await reread() } } label: { Text("orientScore.page.reread", tableName: "OrphanMounts") }
                    }
                    .accessibilityIdentifier("orientScore.rereadFailed")
                }
                OrientScoreReadyContent(summary: summary, facts: facts, score: model.loadedScore, session: orientScoreSession,
                                        settlement: settlement)
                // pp10 (12-10): MP orient-score/index.wxml ends with two text buttons, 刷新计分 then 选择其他对局
                // (`canChoose`: this player has more than one round here). It was a toolbar pill; it now sits last.
                if model.canChooseOther, model.loadedScore != nil {
                    // MP `cy-btn variant="text"`: a bare full-width text button.
                    Button { Task { await model.chooseAnother() } } label: { Text("orientScore.choose.other") }
                        .buttonStyle(.cy(.text))
                        .accessibilityIdentifier("orientScore.chooseOther")
                }
            }
        }
    }

    /// Mini-program `cy-empty` titles. The button is 重新读取, or 返回 when the link itself is rejected.
    @ViewBuilder private var readFailure: some View {
        switch model.readIssue {
        case .signIn:
            CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "orientScore.signIn.title",
                         messageIdentifier: "orientScore.signIn",
                         actionTitle: rootSignIn.isAvailable ? "orientScore.signIn.action" : "pp10.orientScore.reread",
                         actionIdentifier: "orientScore.signIn.action") {
                let reader = model
                if rootSignIn.isAvailable { rootSignIn(then: { Task { await reader.load() } }) } else { Task { await reader.load() } }
            }
        case .ownAccount:
            failureState("orientScore.page.ownAccount", identifier: "orientScore.ownAccount") { Task { await model.load() } }
        case .disabled:
            failureState("orientScore.page.disabled", identifier: "orientScore.disabled") { Task { await model.load() } }
        case .badEntry:
            failureState("orientScore.page.badEntry", identifier: "orientScore.badEntry", action: "orientScore.page.back") { dismiss() }
        case .missingRound, .offline:
            failureState("orientScore.page.offline", identifier: "orientScore.error") { Task { await model.load() } }
        }
    }

    private func failureState(_ title: LocalizedStringKey, identifier: String,
                              action: LocalizedStringKey = "orientScore.page.reread",
                              perform: @escaping () -> Void) -> some View {
        CYEmptyState(systemImage: "exclamationmark.triangle", title, tableName: "OrphanMounts",
                     messageIdentifier: identifier, actionTitle: action, actionIdentifier: identifier + ".action",
                     kind: .failure, action: perform)
    }
}

@available(macOS 14.0, *)
@MainActor struct OrientScoreReadyContent: View {
    let summary: OrientScoreSummary
    /// `OrientScorePage.Facts` for the same score: total, settlement, and timeline numbers (em dash when unknown).
    var facts: OrientScorePage.Facts? = nil
    var score: OrientSessionScore? = nil
    var session: AppSession? = nil
    /// PLY-25-2: sync / settle / receipt (MP orient-score). Nil in fixtures.
    var settlement: OrientScoreSettlementModel? = nil
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    /// MP `boardState` ('' / loading / error / ready). Rows stay on this card.
    @State private var boardLoading = false
    @State private var boardFailed = false
    @State private var board: OrientSessionLeaderboard?
    /// Timeline 「申诉这一条」: the review section opens the appeal sheet for this entry.
    @State private var rowAppeal: Int?
    /// True while that sheet is submitting or waiting for confirm.
    @State private var reviewBusy = false
    /// pq-member: 申诉漏记任务 / 提出成绩争议 tapped in their MP cards; the review section opens the sheet.
    @State private var requestedForm: OrientReviewSheetKind?
    /// pq-member: the review write's state, mirrored from the review section so the page can report it.
    @State private var reviewState: OrientScoreReviewModel.State = .idle
    @Environment(\.offlineWriteSession) private var offlineWriteSession

    private var reviewSubmitter: (submitter: OrientScoreReviewModel.Submitter, makeKey: () -> String)? {
        guard let score, let session else { return nil }
        return OrientScoreReviewFactory.makeSubmitter(OrientScoreReviewContext(session: session, score: score, entryID: { nil }))
    }

    var body: some View {
        Group {
            totalCard
                // A sent appeal or dispute is read back at once, so its row says 申诉处理中 and is not sent twice. A failed one
                // too: an earlier appeal may be the one that arrived.
                .onChange(of: reviewState) { _, now in
                    guard let settlement else { return }
                    switch now {
                    case .submitted, .failed: Task { await settlement.reload() }
                    default: break
                    }
                }
            if let settlement { OrientScorePendingCardHost(model: settlement) }
            settlementCard
            if !summary.recoveries.isEmpty { recoveriesCard }
            if session != nil, score != nil {
                // The board was read for the earlier score.
                boardCard.onChange(of: score) { _, _ in board = nil; boardFailed = false }
            }
            timelineCard
            reviewsCard(title: "orientScore.appeals", emptyText: "orientScore.appeals.empty", rows: summary.appeals)
            // MP orient-score/index.wxml:87-89: 成绩争议 opens with 争议提交截止时间 when the round has one.
            reviewsCard(title: "orientScore.disputes", emptyText: "orientScore.disputes.empty", rows: summary.disputes,
                        deadline: summary.disputeDeadline, offersDispute: reviewSubmitter != nil && score?.canDispute == true)
            // pq-member: MP orient-score/index.wxml:76 / 91 put 申诉漏记任务 at the end of 计分时间线 and 提出成绩争议 at the
            // end of 成绩争议; those cards draw the buttons, the timeline card hosts the sheets, and the write status is
            // reported here. Without a submitter the writes stay hidden, as before.
            if reviewSubmitter != nil, reviewStatusVisible {
                OrientScoreCard {
                    OrientScoreReviewStatusLine(state: reviewState)
                }
            }
            // MP orient-score/index.wxml:97 ends the page with a text button 「刷新计分」 (`cy-btn variant="text"`).
            if let settlement {
                Button { Task { await settlement.reload() } } label: { Text("orientScore.refresh") }
                    .buttonStyle(.cy(.text))
                    .accessibilityIdentifier("orientScore.refresh")
            }
        }
    }

    private var totalCard: some View {
        OrientScoreCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // Round 4: MP head line 「本局计分 · {phase}」 (orient-score wxml:20); no session id (PG-090).
                // MP .score-title: var(--cy-type-card-title), 600, text-primary.
                Text("orientScore.titlePhase \(summary.phase)").cyText(.cardTitle, weight: .semibold)
                // MP .score-total: var(--cy-type-page-title), 700, tabular numbers.
                Text(verbatim: OrientScoreFormat.withUnit(facts?.totalText ?? summary.total))
                    .cyText(.pageTitle, weight: .bold, monospacedDigit: true)
                    .contentTransition(reduceMotion ? .opacity : .numericText())
                    .accessibilityLabel(summary.totalAccessibility)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("orientScore.total")
            // MP score card lists each dimension under the total, with no 「得分构成」 heading.
            ForEach(summary.dimensions) { row in
                OrientScoreRow {
                    Text(row.label)
                } value: {
                    Text(OrientScoreFormat.withUnit(row.value))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var settlementCard: some View {
        OrientScoreCard("orientScore.settlement") {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) { // MP .score-card gap var(--cy-space-3)
                switch facts?.settlement {
                case .settled(let total, let points, let xp)?:
                    Text("orientScore.settled \(OrientScoreFormat.withUnit(total))").cyText(.meta)
                    Text("orientScore.rewards \(points) \(xp)").cyText(.meta)
                    settlementAtLine
                case .unknown?:
                    // a11y-dt r3: the unknown settlement dash is spoken "Unknown" / "未知".
                    Text(verbatim: OrientScorePage.unknownDisplay).cyText(.meta)
                        .accessibilityLabel(Text("growth.unknownValue"))
                case .absent?:
                    EmptyView()
                case nil:
                    if let settlement = summary.settlement {
                        Text("orientScore.settled \(OrientScoreFormat.withUnit(settlement.total))").cyText(.meta)
                        Text("orientScore.rewards \(String(settlement.points)) \(String(settlement.xp))").cyText(.meta)
                        settlementAtLine
                    }
                }
                if case .settled? = facts?.settlement {
                    EmptyView()
                } else if let notice = summary.settlementNotice {
                    Text(notice).cyText(.meta).foregroundStyle(CYDS.Tone.text2) // MP .score-muted
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let settlement { OrientScoreSettlementActions(model: settlement) }
            }
        }
    }

    /// MP `score.settlement.at` = `time(settledAt)`. A number uses the timeline clock. A string is shown as sent.
    /// Missing, null, or anything the clock leaves blank is omitted. No invented time.
    @ViewBuilder private var settlementAtLine: some View {
        if let when = settlementAtText {
            Text(verbatim: when)
                .cyText(.meta) // MP .score-muted: var(--cy-type-label), text-secondary
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("orientScore.settlement.at")
        }
    }

    private var settlementAtText: String? {
        guard let raw = score?.settlement?.settledAt else { return nil }
        let text = OrientScoreClock.display(raw, locale: locale)
        return text.isEmpty ? nil : text
    }

    private var reviewStatusVisible: Bool {
        switch reviewState {
        case .idle, .awaitingConfirmation: return false
        default: return true
        }
    }

    /// MP `disabled="{{busy || !!pending || item.appealPending}}"`. Busy is an in-flight write.
    /// Pending is an unconfirmed settlement operation, including one waiting on manual review or an unreadable journal.
    private var appealWritesLocked: Bool {
        if reviewBusy { return true }
        guard let settlement else { return false }
        return settlement.busy || settlement.pendingKind != nil || settlement.needsManualReview || settlement.journalUnreadable
    }

    /// MP `score.recoveries`: 历史操作人工核对. Shown only when the server sent rows.
    private var recoveriesCard: some View {
        OrientScoreCard("orientScore.recoveries.title") {
            ForEach(summary.recoveries) { row in
                OrientScoreEntry {
                    (Text(LocalizedStringKey(recoveryKind(row.kind)))
                        + Text(verbatim: " · ")
                        + Text(LocalizedStringKey(row.status == 0 ? "orientScore.recoveries.pending" : "orientScore.recoveries.noted")))
                    if !row.note.isEmpty {
                        Text("orientScore.recoveries.note \(row.note)")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("orientScore.recoveries")
            }
        }
    }

    private func recoveryKind(_ kind: String) -> String {
        switch kind {
        case "SYNC": return "orientScore.kind.sync"
        case "SETTLE": return "orientScore.kind.settle"
        case "APPEAL": return "orientScore.review.appeal"
        case "DISPUTE": return "orientScore.review.dispute"
        default: return "orientScore.recoveries.kindFallback"
        }
    }

    /// MP orient-score wxml 本场榜单: the rows paint on this card. ROUTE rows say 已到结局 / 未到结局;
    /// the 本人名次 line always uses the point score.
    private var boardCard: some View {
        OrientScoreCard("orientScore.board.title") {
            Button { Task { await loadBoard() } } label: {
                Text(LocalizedStringKey(boardLoading ? "orientScore.board.loading" : "orientScore.board.open"))
            }
            .buttonStyle(.cy(.secondary)) // MP `cy-btn variant="secondary"` 看本场榜单
            .disabled(boardLoading)
            .accessibilityIdentifier("orientScore.board.open")
            if boardFailed {
                // MP plain `<text>`: page size, text-primary.
                Text("orientScore.board.failed")
                    .accessibilityIdentifier("orientScore.board.failed")
            }
            if let board {
                if board.list.isEmpty {
                    Text("orientScore.board.empty")
                        .accessibilityIdentifier("orientScore.board.empty")
                }
                ForEach(board.list, id: \.rowKey) { row in
                    OrientScoreRow {
                        Text(verbatim: "\(row.rank) · ")
                            + (row.mine ? Text("orientScore.board.mine") : Text("orientScore.board.player"))
                    } value: {
                        Text(verbatim: boardRowValue(row, mode: board.mode))
                    }
                    .accessibilityElement(children: .combine)
                }
                if let me = board.me {
                    Text("orientScore.page.boardMe \(String(me.rank)) \(OrientScoreFormat.withUnit(OrientScoreFormat.centi(me.scoreCenti))) \(boardElapsed(me.elapsedMs))",
                         tableName: "OrphanMounts")
                        .accessibilityIdentifier("orientScore.board.me")
                }
            }
        }
    }

    private func boardRowValue(_ row: OrientSessionLeaderboard.Row, mode: OrientSessionLeaderboard.Mode) -> String {
        let value: String
        if mode == .route {
            value = appLocalized(row.reachedEnding ? "orientScore.board.reached" : "orientScore.board.notReached", locale: locale)
        } else {
            value = OrientScoreFormat.withUnit(OrientScoreFormat.centi(row.scoreCenti))
        }
        return "\(value) · \(boardElapsed(row.elapsedMs))"
    }

    private func boardElapsed(_ ms: Int?) -> String {
        // mm:ss as on the 同行者榜 of the run, not a count of milliseconds.
        if let ms { return PlayToolsSessionStats.clock(milliseconds: ms) }
        return appLocalized("orientScore.board.elapsedUnknown", locale: locale)
    }

    private func loadBoard() async {
        guard !boardLoading else { return }
        guard let session, let score, let read = OrientScoreBoardRead.make(session: session) else {
            boardFailed = true; return
        }
        boardLoading = true; boardFailed = false; board = nil
        defer { boardLoading = false }
        do {
            let value = try await read(score.sessionID)
            guard !Task.isCancelled, value.sessionID == score.sessionID else { return }
            board = value
        } catch is CancellationError {
            return
        } catch {
            boardFailed = true
        }
    }

    private var timelineCard: some View {
        timelineSection
            .overlay {
                // pq-member: the one host for every review sheet (row 申诉这一条, 申诉漏记任务, 提出成绩争议). The buttons sit in
                // the MP cards; without a submitter the row still opens 申诉这一条计分 and reports the gate, as before.
                if let score, let session {
                    OrientScoreReviewSection(session: session, score: score, entries: summary.timeline,
                                             showsActions: false, requestedEntry: $rowAppeal, reviewBusy: $reviewBusy,
                                             requestedForm: $requestedForm, reviewState: $reviewState)
                        .allowsHitTesting(false)
                }
            }
    }

    private var timelineSection: some View {
        OrientScoreCard("orientScore.timeline") {
            let offersAppeal = reviewSubmitter != nil
            if summary.timeline.isEmpty {
                // MP `cy-empty size="sm"` 还没有计分记录: centred semibold body line, no art.
                Text("orientScore.timeline.empty")
                    .cyText(.body, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x6)
            }
            ForEach(summary.timeline) { row in
                OrientScoreEntry {
                    let when = OrientScoreTimelineLine.text(reason: row.reason, when: timelineWhen(row), locale: locale)
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        OrientScoreRow {
                            Text(row.dimension)
                        } value: {
                            Text(OrientScoreFormat.withUnit(row.delta))
                        }
                        Text("orientScore.running \(OrientScoreFormat.withUnit(runningText(row)))")
                        if !when.isEmpty { Text(verbatim: when).foregroundStyle(CYDS.Tone.text2) }
                        // Round 4: MP shows 已撤销 (orient-score wxml:72), never the reversed entry id (PG-090).
                        if row.reversesEntryID != nil {
                            Text("orientScore.reversed").foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: spoken(row, line: when)))
                    // MP wxml: 「申诉处理中」 or the text button 「申诉这一条」, disabled while a write runs or waits. Without a
                    // way to send it there is no button.
                    if row.appealPending {
                        Text("orientScore.appealPending").foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("orientScore.timeline.appealPending.\(row.entryID)")
                    } else if offersAppeal {
                        Button { rowAppeal = row.entryID } label: { Text("orientScore.review.appealEntry") }
                            .buttonStyle(.cy(.text, fullWidth: false))
                            .disabled(appealWritesLocked)
                            .accessibilityIdentifier("orientScore.timeline.appeal.\(row.entryID)")
                    }
                }
            }
            // MP orient-score/index.wxml:76: 申诉漏记任务 closes the 计分时间线 card (only when appeal writes are offered).
            if offersAppeal {
                Button { requestedForm = .appeal } label: {
                    Text("orientScore.review.appealMissing")
                }
                .buttonStyle(.cy(.secondary))
                .disabled(appealWritesLocked)
                .accessibilityIdentifier("orientScore.review.missing")
                CYScreenOfflineWriteBanner(
                    routes: ["/api/orient/scoring/appeal", "/api/orient/scoring/dispute"],
                    session: offlineWriteSession.session
                )
            }
        }
    }

    /// Everything the entry shows: score and running total, the reason and time, and 已撤销.
    private func spoken(_ row: OrientScoreTimelineRow, line: String) -> String {
        var parts = [row.accessibilitySummary]
        if !line.isEmpty { parts.append(line) }
        if row.reversesEntryID != nil { parts.append(appLocalized("orientScore.reversed", locale: locale)) }
        return parts.joined(separator: LocaleDisplay.isChinese(locale) ? "，" : ", ")
    }

    /// MP `time(row.at)`: a number is the local clock `YYYY年M月D日 周X HH:mm`; any other string is shown as sent.
    private func timelineWhen(_ row: OrientScoreTimelineRow) -> String {
        guard let score else { return "" }
        for item in score.timeline {
            guard case .object(let fields) = item else { continue }
            let id: Int?
            switch fields["entryId"] {
            case .integer(let value): id = value
            case .string(let text): id = Int(text).flatMap { String($0) == text ? $0 : nil }
            default: id = nil
            }
            guard id == row.entryID else { continue }
            return OrientScoreClock.display(fields["at"], locale: locale)
        }
        return ""
    }

    /// Running total from the page facts when present; a missing running total is an em dash, never summed from the delta.
    private func runningText(_ row: OrientScoreTimelineRow) -> String {
        guard let facts else { return row.running }
        return facts.timeline.first(where: { $0.entryID == row.entryID })?.runningText ?? OrientScorePage.unknownDisplay
    }

    private func reviewsCard(title: LocalizedStringKey, emptyText: LocalizedStringKey, rows: [OrientScoreReviewRow],
                             deadline: String? = nil, offersDispute: Bool = false) -> some View {
        OrientScoreCard(title) {
            if let deadline, !deadline.isEmpty {
                Text("orientScore.disputeDeadline \(LocaleDisplay.civil(deadline, locale: locale))")
                    .foregroundStyle(CYDS.Tone.text2) // MP .score-muted
                    .accessibilityIdentifier("orientScore.disputes.deadline")
            }
            if rows.isEmpty {
                Text(emptyText).foregroundStyle(CYDS.Tone.text2) // MP .score-muted
            }
            ForEach(rows) { row in
                OrientScoreEntry {
                    Text(row.statusText)
                    Text(row.reason)
                    if let note = row.note {
                        Text("orientScore.resolution \(note)").foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            // MP orient-score/index.wxml:91: 提出成绩争议 closes the 成绩争议 card (`score.canDispute`).
            if offersDispute {
                Button { requestedForm = .dispute } label: {
                    Text("orientScore.review.disputeEntry")
                }
                .buttonStyle(.cy(.secondary))
                .disabled(appealWritesLocked)
                .accessibilityIdentifier("orientScore.review.dispute")
            }
        }
    }
}

// MARK: - MP score-card pieces (vf-member 12-11)

/// MP orient-score/index.wxss `.score-card`: `--cy-color-bg-surface` fill, 32rpx padding, `--cy-radius-md` (24rpx)
/// corners, a column with gap var(--cy-space-3). `.score-title` (card title, 600) heads it when given. Plain text inside
/// takes the 24rpx page size, text-primary, line-height 1.6.
@available(macOS 14.0, *)
struct OrientScoreCard<Content: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content

    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let title {
                Text(title)
                    .cyText(.cardTitle, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .cyText(.meta)
        .foregroundStyle(CYDS.Tone.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        // MP tokens.wxss:1400 .theme-dark --cy-color-bg-surface rgb(10,10,11) (no CYDS tone carries it).
        .background(MemberVF.rgba(10, 10, 11), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }
}

/// MP `.score-row`: label and value on one line, space-between, gap var(--cy-space-3), tabular numbers.
@available(macOS 14.0, *)
struct OrientScoreRow<Label: View, Value: View>: View {
    private let label: Label
    private let value: Value
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(@ViewBuilder label: () -> Label, @ViewBuilder value: () -> Value) {
        self.label = label()
        self.value = value()
    }

    var body: some View {
        // At accessibility sizes the value goes under the label, so neither is squeezed.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                label.fixedSize(horizontal: false, vertical: true)
                value.monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                label.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                value.monospacedDigit()
            }
        }
    }
}

/// MP `.score-entry`: a column with gap var(--cy-space-2), padding-top var(--cy-space-3) under a 1rpx
/// `--cy-color-border-subtle` top rule.
@available(macOS 14.0, *)
struct OrientScoreEntry<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CYDS.Space.x3)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CYDS.Tone.hairline)
                .frame(height: MemberVF.rpx(1))
                .accessibilityHidden(true)
        }
    }
}

/// The MP pending card (`notice || pending`, index.wxml:25-30) as a score-card; nothing when there is nothing pending.
@available(macOS 14.0, *)
@MainActor struct OrientScorePendingCardHost: View {
    @ObservedObject var model: OrientScoreSettlementModel

    var body: some View {
        if model.noticeKey != nil || model.pendingKind != nil || model.needsManualReview || model.journalUnreadable {
            OrientScoreCard {
                OrientScoreSettlementPendingCard(model: model)
            }
        }
    }
}


/// Mini-program `state === 'choosing'`: the player's own current rounds, each with 「查看此局计分」 (PLY-25-1).
@available(macOS 14.0, *)
@MainActor struct OrientScoreRoundChooser: View {
    let rounds: [OrientSessionView]
    let onChoose: (Int) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Phase and time beside 查看此局计分; stacked at accessibility sizes so neither is squeezed.
    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
    }

    var body: some View {
        OrientScoreCard("orientScore.choose.title") {
            ForEach(rounds, id: \.sessionID) { round in
                OrientScoreEntry {
                rowLayout {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(phaseKey(round.phase))
                        if let started = round.startedAt {
                            Text(verbatim: OrientScoreClock.display(epochMilliseconds: started, locale: locale))
                                .foregroundStyle(CYDS.Tone.text2) // MP .score-muted
                        }
                    }
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 8)
                    Button("orientScore.choose.view") { onChoose(round.sessionID) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("orientScore.choose.\(round.sessionID)")
                }
                }
            }
        }
        .accessibilityIdentifier("orientScore.chooser")
    }

    private func phaseKey(_ phase: OrientSessionPhase) -> LocalizedStringKey {
        // MP orient-score-view.js:50 chooser phases: 待开始 / 进行中 / 已完成 / 已放弃 / 已取消资格.
        switch phase {
        case .prepared: return "orientScore.choose.phase.prepared"
        case .running: return "orientScore.choose.phase.running"
        case .finished: return "orientScore.choose.phase.finished"
        case .abandoned: return "orientScore.choose.phase.abandoned"
        case .disqualified: return "orientScore.phase.disqualified"
        }
    }
}

/// `subpackageMember/orient-score/index?topicId=&activityId=&sessionId=` for the page router. A missing provider
/// (no regional configuration) shows the same empty state as a round-less player.
@available(macOS 14.0, *)
@MainActor struct OrientScoreDeepLinkScreen: View {
    let session: AppSession
    let topicID: Int
    var activityID: Int = 0
    var sessionID: Int? = nil

    var body: some View {
        if let rounds = session.orientScoreRoundsLoader(topicID: topicID, activityID: activityID) {
            OrientScoreView(model: OrientScoreModel(rounds: rounds, initialSessionID: sessionID))
                .environment(\.orientScoreSession, session)
        } else {
            CYEmptyState(systemImage: "tray", "orientScore.empty.title",
                         messageIdentifier: "orientScore.empty")
                .cyDomainScreen(.player)
                .cyPushedChrome(domain: .player)
                .cyPageTitle("orientScore.title")
        }
    }
}

/// subpackageMember/orient-score entry from the participation/activity detail (source `participation-result-entry`).
@available(macOS 14.0, *)
@MainActor struct OrientScoreEntryLink: View {
    let rounds: (Int?) async throws -> OrientScoreLoad
    var session: AppSession? = nil
    var body: some View {
        Section {
            NavigationLink {
                OrientScoreView(model: OrientScoreModel(rounds: rounds))
                    .environment(\.orientScoreSession, session)
            } label: {
                // PLY-25-7: one entry label, mini-program 「定向成绩」.
                Label("orientScore.entry", systemImage: "list.number")
            }
            .accessibilityIdentifier("activity.openOrientScore")
        }
    }
}

#if DEBUG
@available(macOS 14.0, *)
private enum OrientScoreFixtures {
    static let score: OrientSessionScore = {
        let json = "{\"sessionId\":9,\"topicId\":3,\"activityId\":0,\"status\":1,\"totalCenti\":1700,"
            + "\"byDimension\":{\"TASK\":2000,\"PUZZLE\":0,\"BONUS\":0,\"PENALTY\":-300,\"ADJUSTMENT\":0},"
            + "\"timeline\":[{\"entryId\":30,\"dimension\":\"TASK\",\"deltaCenti\":2000,\"runningCenti\":2000,\"reasonCode\":\"TASK_DONE\"},"
            + "{\"entryId\":31,\"dimension\":\"PENALTY\",\"deltaCenti\":-300,\"runningCenti\":1700,\"reasonCode\":\"LATE\"}],"
            + "\"settlement\":null,\"appeals\":[],\"disputes\":[]}"
        return try! JSONDecoder().decode(OrientSessionScore.self, from: Data(json.utf8))
    }()
}

@available(macOS 14.0, *)
private struct PreviewFailure: Error {}

#Preview("Orient score · ready") {
    NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { OrientScoreFixtures.score })) }
}
#Preview("Orient score · empty") {
    NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { nil })) }
}
#Preview("Orient score · error") {
    NavigationStack { OrientScoreView(model: OrientScoreModel(loader: { throw PreviewFailure() })) }
}
#endif

/// PLY-25-3: `GET /api/orient/scoring/session/{id}/leaderboard` on the same c6 service and live session token as the
/// score read (`CloudB3SessionBridge.orientLoader`). Read only. The card paints the rows itself.
@MainActor enum OrientScoreBoardRead {
    static func make(session: AppSession) -> ((Int) async throws -> OrientSessionLeaderboard)? {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return nil }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let access = session.squareGovernanceAccess()
        return { sessionID in
            guard let token = access.token, AuthRequestBuilder.isValidToken(token) else { throw APIError.unauthorized }
            return try await service.leaderboard(sessionID: sessionID, token: token)
        }
    }
}

/// The second line of a ledger row: the server's reason when it is a sentence for players, then the time. `reasonCode`
/// is mostly a code (TASK_DONE), which nobody can read, and its sentences are Chinese.
enum OrientScoreTimelineLine {
    static func text(reason: String, when: String, locale: Locale) -> String {
        let sentence = LocaleDisplay.isChinese(locale) ? PlayerSafeMessage.display(reason) : nil
        return [sentence, when.isEmpty ? nil : when].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Mini-program `formatDateTimeForDisplay` for a numeric epoch (local clock, same as `new Date(ms)`).
/// Chinese paints `YYYY年M月D日 周X HH:mm`. Any other locale uses that locale's year, month, day, weekday, and time.
enum OrientScoreClock {
    static func display(epochMilliseconds: Int, locale: Locale) -> String {
        display(Date(timeIntervalSince1970: TimeInterval(epochMilliseconds) / 1000), locale: locale)
    }

    static func display(_ value: OrientSessionJSON?, locale: Locale) -> String {
        switch value {
        case .integer(let milliseconds):
            return display(epochMilliseconds: milliseconds, locale: locale)
        case .number(let milliseconds) where milliseconds.isFinite:
            return display(Date(timeIntervalSince1970: milliseconds / 1000), locale: locale)
        case .string(let text):
            return text
        default:
            return ""
        }
    }

    static func display(_ date: Date, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        if LocaleDisplay.isChinese(locale) {
            let parts = calendar.dateComponents([.year, .month, .day, .weekday, .hour, .minute], from: date)
            let weeks = ["", "周日", "周一", "周二", "周三", "周四", "周五", "周六"]
            let week = weeks[parts.weekday ?? 1]
            return "\(parts.year ?? 0)年\(parts.month ?? 0)月\(parts.day ?? 0)日 \(week) \(pad(parts.hour)):\(pad(parts.minute))"
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate("yMMMdEEEjmm")
        return formatter.string(from: date)
    }

    private static func pad(_ value: Int?) -> String {
        let number = value ?? 0
        return number < 10 ? "0\(number)" : String(number)
    }
}
