import Foundation
import Observation
import CheinDesign
import CheinRoute
import L05Journey

/// batch 28: live data for the native journey-settle (`L05JourneySettleData`), the result of one finished run.
/// A thin adapter around the older `PlayerJourneySettleModel` (`App/PlayerJourneyReadBindings.swift`): the same report
/// read, the same rank menu and board reads, the same rating write with its kept request id, and the same referral
/// link issued on the share tap, in the same order and behind the same guards (`AuthRequestBuilder.isValidToken`,
/// `MPCommerceGate`). No new call, no Core change.
///
/// 完局优惠卡 / 推荐下一程 lead to passes, which iOS 1.0 does not sell: the model gets no pass reader here, so it never
/// reads an offer, and the native page has no place for one.
@MainActor @Observable final class L05JourneySettleLive: L05JourneySettleData {
    @ObservationIgnored private weak var session: AppSession?
    /// One source per session, as `mpParityPlayerReads()` keeps one for the old screens.
    @ObservationIgnored private var source: JourneyLoopSource?
    /// Observed by the open page: another account, or a real sign-out, clears it and reads the run again.
    private(set) var l05SettleAccountEpoch = 0
    /// Observed by the open page: the same person back after an expired sign-in; the draft stays.
    private(set) var l05SettleReadAgain = 0

    init(session: AppSession) {
        self.session = session
    }

    private func journeySource() -> JourneyLoopSource? {
        if let source { return source }
        let made = session?.composition.playerJourneySource()
        source = made
        return made
    }

    var l05ReadsRuns: Bool { journeySource() != nil }

    static func scope(_ ask: JourneySettleAsk) -> JourneyRunScope {
        var scope = JourneyRunScope()
        scope.activityID = ask.activityID
        scope.topicID = ask.topicID
        scope.runID = ask.runID
        scope.teamID = ask.teamID
        return scope
    }

    func l05OpenSettle(_ ask: JourneySettleAsk) -> (any L05SettleRun)? {
        guard let session, let source = journeySource() else { return nil }
        // Exactly what `fillingPlayerJourneyReads` builds for the old screen, without the pass reader (no offer).
        let model = PlayerJourneySettleModel(scope: Self.scope(ask), source: source, token: { [weak session] in session?.token },
                                             onSignInExpired: { [weak session] credential in
            // The app's own expiry, as journey-landing does it: the page shows 登录后查看结算.
            guard let session else { return }
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: credential)
        })
        return L05SettleRunLive(model: model, signedIn: { [weak session] in
            guard let token = session?.token else { return false }
            return AuthRequestBuilder.isValidToken(token)
        })
    }

    /// The report's own model: the boards the settle leaves out (队伍, 世界榜) with the same reads and guards.
    func l05OpenReportRank(_ ask: JourneySettleAsk) -> (any L05RankRun)? {
        guard let session, let source = journeySource() else { return nil }
        let model = PlayerJourneyReportModel(scope: Self.scope(ask), source: source, token: { [weak session] in session?.token })
        return L05ReportRankLive(model: model, expire: { [weak session] in
            // The model says only that the server refused this sign-in: it ends here as elsewhere, so 登录 can sign in again.
            guard let session, let credential = session.token else { return }
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: credential)
        })
    }

    /// `NativeSessionLinkIntake`, when the account id changes. `held` is `session.expiredPages.isHeld` (as
    /// `CheinDataL19CityPetLive` reads it): an expired sign-in keeps the page and its draft; the same person signing in
    /// again reads the run again with the draft kept; only a real sign-out or another account clears the page.
    static func accountChanged(from old: Int?, to new: Int?, held: Bool) {
        guard let settle = CheinData.resolve(L05JourneySettleData.self) as? L05JourneySettleLive else { return }
        switch L05SettleAccountChange.decide(old: old, new: new, held: held) {
        case .keep: break
        case .readAgain: settle.l05SettleReadAgain += 1
        case .clear: settle.l05SettleAccountEpoch += 1
        }
    }

    /// `NativeSessionLinkIntake`: the native page for a settle link (ids only, digits only); nil keeps the old screen
    /// (no provider, `pub=1`, or a link the parity router refuses).
    static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {
        guard link.page == "subpackageJourney/pages/settle/index", link.query["pub"] != "1",
              CheinData.resolve(L05JourneySettleData.self) is L05JourneySettleLive,
              case .journeySettle(let scope)? = MPParityRoute(miniProgramPath: link.page, query: link.query) else { return nil }
        var params: [String: String] = [:]
        if let id = scope.activityID { params["activityId"] = id }
        if let id = scope.topicID { params["topicId"] = id }
        if let id = scope.runID { params["runId"] = id }
        if let id = scope.teamID { params["teamId"] = id }
        params = JourneySettleAsk.params(params)
        guard JourneySettleAsk.from(params) != nil else { return nil }
        return CheinOpenRequest(page: "journey-settle", params: params)
    }
}

@MainActor enum L05JourneySettleLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L05JourneySettleData.self, L05JourneySettleLive(session: session))
    }
}

/// One opened settle: the older model, read as the native page's values. Every value reads an `@Observable`
/// property of the model, so the page redraws whenever the model changes.
@MainActor final class L05SettleRunLive: L05SettleRun {
    private let model: PlayerJourneySettleModel
    private let signedIn: () -> Bool

    init(model: PlayerJourneySettleModel, signedIn: @escaping () -> Bool) {
        self.model = model
        self.signedIn = signedIn
    }

    var l05Live: L05SettleLive { L05SettleMapping.live(model.phase, topicName: model.topicName, canShare: model.shareURL != nil) }
    var l05Rank: L05SettleRank { L05SettleMapping.rank(model.rank) }
    var l05Rate: L05SettleRate { L05SettleMapping.rate(model.rate) }
    var l05SignInShown: Bool { PlayerJourneySignInBridge.shared.presented }

    func l05Load() { model.load() }

    /// The model's own request (`PlayerJourneySettleModel.signIn`), with its reason in the language of the page.
    func l05SignIn() {
        PlayerJourneySignInBridge.shared.request(reason: appLocalized("mp.settle.auth", locale: L05AppSentence.locale))
    }

    func l05LoadRank() { model.loadRank() }

    func l05SelectRankScope(_ kind: L05SettleRankKind) {
        guard let scope = model.rank.tabs.first(where: { L05SettleMapping.kind($0.kind) == kind }) else { return }
        model.selectRankScope(scope)
    }

    func l05SelectRankPeriod(_ period: L05SettleRankPeriod) {
        model.selectRankPeriod(period == .week ? .week : .all)
    }

    /// The model reads in its own task; this waits for the answer (at most 15 s) so pull to refresh ends with it and
    /// says whether it came back. A sign-in that is gone is a refusal (`signedOut`), not a failed refresh.
    func l05RefreshRank() async -> L05SettleRefresh {
        guard signedIn() else { return .signedOut }
        model.loadRank()
        for _ in 0..<150 {
            switch model.rank.phase {
            case .loading: break
            case .failed: return signedIn() ? .failed : .signedOut
            case .empty, .ready, .refreshing: return .done
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
            if Task.isCancelled { return .cancelled }
        }
        return Task.isCancelled ? .cancelled : .failed
    }

    /// Only from the 提交 tap, never while one is on its way. The model sends nothing again once a rating was accepted,
    /// and a retry of the same draft keeps its request id (an answer that never came is not a second rating).
    func l05Submit(_ review: L05SettleReview) {
        guard model.rate != .busy, review.missing == nil else { return }
        let contents = L05SettleMapping.contents(review)
        guard !contents.isEmpty else { return }
        model.submitRating(stars: review.stars, text: contents)
    }

    /// The referral link signed on the tap (MP settle/index.js:264-279), else the run's public link.
    func l05IssueShareLink() async -> String? {
        guard case .ready = model.phase else { return nil }
        let issued = await model.issueShareURL()
        return (issued ?? model.shareURL)?.absoluteString
    }
}

/// 榜单 of one report: the older report model, read as the board's values (Observation, as `L05SettleRunLive`).
@MainActor final class L05ReportRankLive: L05RankRun {
    private let model: PlayerJourneyReportModel
    private let expire: () -> Void

    init(model: PlayerJourneyReportModel, expire: @escaping () -> Void) {
        self.model = model
        self.expire = expire
    }

    var l05Live: L05SettleLive { L05SettleMapping.live(model.phase) }
    var l05Rank: L05SettleRank { L05SettleMapping.rank(model.rank) }
    var l05SignInShown: Bool { PlayerJourneySignInBridge.shared.presented }

    func l05Load() { model.load() }

    func l05SignIn() {
        expire()
        PlayerJourneySignInBridge.shared.request(reason: appLocalized("mp.report.auth", locale: L05AppSentence.locale))
    }

    func l05LoadRank() { model.loadRank() }

    func l05SelectRankScope(_ kind: L05SettleRankKind) {
        let boards = model.rank.tabs + model.rank.more
        guard let scope = boards.first(where: { L05SettleMapping.kind($0.kind) == kind }) else { return }
        model.selectRankScope(scope)
    }

    func l05SelectRankPeriod(_ period: L05SettleRankPeriod) {
        model.selectRankPeriod(period == .week ? .week : .all)
    }
}

/// The older journey models write their own sentences from the catalog in the phone's language, while the native pages
/// follow the language chosen in the app. This finds the catalog sentence again and says it in the page's language; a
/// sentence of the server is never touched. Shared by journey-landing, journey-seats and journey-settle.
enum L05AppSentence {
    typealias Sentence = (Locale) -> String

    /// The language of the native pages (`CheinNativeUI.currentLang`), not the phone's.
    static var locale: Locale { Locale(identifier: CheinNativeUI.currentLang == .en ? "en" : "zh-Hans") }

    static func matches(_ message: String, _ sentence: Sentence) -> Bool {
        let languages: [Locale] = [.current, Locale(identifier: "zh-Hans"), Locale(identifier: "en")]
        return languages.contains { sentence($0) == message }
    }

    static func shown(_ message: String, in locale: Locale = L05AppSentence.locale, _ own: [Sentence]) -> String {
        guard let sentence = own.first(where: { matches(message, $0) }) else { return message }
        return sentence(locale)
    }

    static func shown(_ message: String, in locale: Locale = L05AppSentence.locale, keys: [String.LocalizationValue]) -> String {
        let own: [Sentence] = keys.map { key in { (locale: Locale) -> String in appLocalized(key, locale: locale) } }
        return shown(message, in: locale, own)
    }
}

/// The old model's values → the native page's values. Pure, so it is read the same way every time.
enum L05SettleMapping {
    static func live(_ phase: JourneySettlePhase, topicName: String?, canShare: Bool) -> L05SettleLive {
        switch phase {
        case .loading: return .loading
        case .missing: return .missing
        case .auth: return .signedOut
        case .failed(let gone): return gone ? .gone : .failed
        case .notFinished: return .notFinished
        case .ready(let report): return .ready(content(report, topicName: topicName, canShare: canShare))
        }
    }

    /// The report's phase for its board: a run that can be read has one, whatever its result.
    static func live(_ phase: JourneyReportPhase) -> L05SettleLive {
        switch phase {
        case .loading: return .loading
        case .missing: return .missing
        case .auth: return .signedOut
        case .gone, .denied: return .gone
        case .failed: return .failed
        case .ready: return .ready(L05SettleContent())
        }
    }

    static func content(_ report: JourneyReport, topicName: String?, canShare: Bool) -> L05SettleContent {
        let result: L05SettleResult?
        switch report.result {
        case .legitimate: result = .cleared
        case .assisted: result = .assisted
        case .ended: result = .ended
        case .inProgress, .notStarted, nil: result = nil
        }
        let start: L05SettleStart? = report.startModeText.map { (text: String) -> L05SettleStart in
            switch text {
            case "桌面完成": return .desk
            case "替代站开局": return .alternate
            default: return .other(text)
            }
        }
        // The old screen shows the place only with its basis (completed stops); so does the native page.
        let rank = report.rankBasisCount != nil ? report.rank : nil
        return L05SettleContent(
            title: topicName, result: result, dateText: report.dateLabel, score: report.score, nodesText: report.nodesText,
            rank: rank, assistedCount: report.showsAssistedCount ? report.assistedCount : 0, flawless: report.flawless,
            start: report.showsStartMode ? start : nil, coverURL: report.coverURL, canShare: canShare,
            medalURL: report.medalImageURL, medalName: report.medalName,
            quote: report.endingQuote.flatMap { PostGameRunReport.shareQuote($0) }
        )
    }

    static func kind(_ kind: JourneyRankScope.Kind) -> L05SettleRankKind? {
        switch kind {
        case .quest: .everyone
        case .team: .team
        case .teams: .teams
        case .world: .world
        // Their codes come only with a link, and no page of the mini-program or the app sends them.
        case .city, .country, .club: nil
        }
    }

    static func rank(_ state: JourneyRankState) -> L05SettleRank {
        let tabs = state.tabs.compactMap { kind($0.kind) }
        let phase: L05SettleRankPhase
        var mine: Int?
        var percent: Int?
        var basis: L05SettleRankBasis?
        var window: String?
        switch state.phase {
        case .loading: phase = .loading
        case .failed(let message):
            // The projection's own sentence for a 403 on the team board; every other failure can be read again.
            let refused = message.map { L05AppSentence.matches($0) { G1TJ.string("g1tj.rank.teamMembersOnly", locale: $0) } }
            phase = refused == true ? .membersOnly : .failed
        case .empty: phase = .empty
        case .ready(let board), .refreshing(let board):
            let rows = board.entries.map(entry)
            phase = rows.isEmpty ? .empty : .ready(rows)
            mine = board.heroRank
            percent = board.topPercent
            basis = board.basis.map(Self.basis)
            window = board.windowText
        }
        let more = state.more.compactMap { kind($0.kind) }
        return L05SettleRank(tabs: tabs, scope: state.scope.flatMap { kind($0.kind) },
                             period: state.period == .week ? .week : .all, phase: phase,
                             myPlace: mine, topPercent: percent, basis: basis, windowText: window, more: more)
    }

    static func basis(_ basis: JourneyRankBoard.Basis) -> L05SettleRankBasis {
        switch basis {
        case .completedNodes: .stops
        case .completedTasks: .tasks
        case .wholeTeam: .teamTasks
        }
    }

    static func entry(_ row: JourneyRankEntry) -> L05SettleRankEntry {
        let avatar = row.avatarURL.flatMap { $0.scheme?.lowercased() == "https" ? $0.absoluteString : nil }
        // A team member without a name is 队员 / Teammate, in the page's language.
        let name = row.name.map { L05AppSentence.shown($0, [{ G1TJ.string("g1tj.rank.teammate", locale: $0) }]) }
        return L05SettleRankEntry(id: row.id, place: row.rank, name: name, avatarURL: avatar, score: row.scoreText, mine: row.mine)
    }

    static func rate(_ state: JourneyRateState) -> L05SettleRate {
        switch state {
        case .idle: return .idle
        case .busy: return .busy
        case .thanks: return .thanks
        case .error(let message): return .failed(note(message))
        }
    }

    /// The model's three catalog sentences, in whichever language it wrote them: the page says each in its own.
    static func note(_ message: String) -> L05SettleRateNote {
        if L05AppSentence.matches(message, { appLocalized("mp.settle.rate.netKept", locale: $0) }) { return .kept }
        if L05AppSentence.matches(message, { appLocalized("mp.settle.rate.unavailable", locale: $0) }) { return .blocked }
        if message == MPText.unknown { return .denied }
        if L05AppSentence.matches(message, { appLocalized("mp.settle.rate.failed", locale: $0) }) { return .denied }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .denied : .server(trimmed)
    }

    /// MP `_reviewText` (Core `JourneySettleReview`): `[剧透]`, `[氛围s/玩法p/实景r]`, then tags and the line.
    static func contents(_ review: L05SettleReview) -> String {
        var draft = JourneySettleReview()
        draft.pickStar(review.stars)
        for (index, dimension) in JourneySettleReview.Dimension.allCases.enumerated() where review.dims.indices.contains(index) {
            draft.pickDim(dimension, review.dims[index])
        }
        draft.spoiler = review.spoiler
        return draft.contents(tags: review.tags, text: review.text)
    }
}
