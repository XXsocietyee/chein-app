import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L05Journey

// batch 28: journey-settle on live data. The page's own rules (which run a link may open, which approved state a
// live answer draws, what a rating needs before it is sent, the podium) are pinned here without a view.

@MainActor private final class StubSettle: L05JourneySettleData {
    let l05SettleAccountEpoch = 0
    let l05SettleReadAgain = 0
    func l05OpenSettle(_ ask: JourneySettleAsk) -> (any L05SettleRun)? { nil }
}

@MainActor private final class ClosedSettle: L05JourneySettleData {
    let l05SettleAccountEpoch = 0
    let l05SettleReadAgain = 0
    let l05ReadsRuns = false
    func l05OpenSettle(_ ask: JourneySettleAsk) -> (any L05SettleRun)? { nil }
}

/// With the settle provider a hosted journey-settle is the live page (it reads its own link ids); without it the
/// page stays on missing-param as before. The other journey pages are unchanged by it.
@MainActor @Test func settleIsTheLivePageOnlyWithTheSettleProvider() {
    CheinData.reset()
    #expect(L05Entry.resolve("journey-settle", hosted: true) == .missing("missing-param"))
    CheinData.register(L05JourneySettleData.self, StubSettle())
    #expect(L05Entry.resolve("journey-settle", hosted: true) == .local)
    #expect(L05Entry.resolve("journey-seats", hosted: true) == .missing("missing-param"))
    #expect(L05Entry.resolve("journey-landing", hosted: true) == .missing("missing-param"))
    CheinData.reset()
}

@MainActor @Suite("journey-settle live")
struct JourneySettleLiveTests {
    @Test func askTakesOnlyPlainIds() {
        let ask = JourneySettleAsk.from(["activityId": "9", "runId": "55", "topicName": "外滩夜行", "ref": "abc"])
        #expect(ask == JourneySettleAsk(activityID: "9", runID: "55"))
        #expect(JourneySettleAsk.from(["topicId": "4", "teamId": "12"]) == JourneySettleAsk(topicID: "4", teamID: "12"))
        // Neither an activity nor a topic: missing-param.
        #expect(JourneySettleAsk.from(["runId": "55"]) == nil)
        #expect(JourneySettleAsk.from([:]) == nil)
        // A bad id drops the whole ask instead of reading another run.
        #expect(JourneySettleAsk.from(["activityId": "9", "runId": "5x"]) == nil)
        #expect(JourneySettleAsk.from(["activityId": "09"]) == nil)
        #expect(JourneySettleAsk.from(["activityId": "-9"]) == nil)
    }

    @Test func rootParamsKeepOnlyTheRunIds() {
        let raw = ["activityId": "9", "topicId": "abc", "runId": "55", "teamId": "3", "token": "secret", "registrationId": "8"]
        #expect(JourneySettleAsk.params(raw) == ["activityId": "9", "runId": "55", "teamId": "3"])
        #expect(L05JourneyFlow.rootParams("journey-settle", raw) == ["activityId": "9", "runId": "55", "teamId": "3"])
        // Each page keeps only its own keys: seats its registration, settle never the registration.
        #expect(L05JourneyFlow.rootParams("journey-seats", raw)["activityId"] == nil)
        #expect(L05JourneyFlow.rootParams("journey-settle", raw)["registrationId"] == nil)
    }

    @Test func linkCarriesIdsOnly() {
        #expect(JourneySettleAsk(activityID: "9", runID: "55").link == "journey-settle?activityId=9&runId=55")
        #expect(JourneySettleAsk(topicID: "4").link == "journey-settle?topicId=4")
        let parsed = L05Frame.parse(JourneySettleAsk(activityID: "9", topicID: "4", runID: "55", teamID: "3").link)
        #expect(parsed.id == "journey-settle")
        #expect(JourneySettleAsk.from(parsed.params) == JourneySettleAsk(activityID: "9", topicID: "4", runID: "55", teamID: "3"))
    }

    @Test func liveAnswersDrawTheApprovedStates() {
        let ready = L05SettleLive.ready(L05SettleContent(title: "外滩夜行"))
        typealias Page = JourneySettleLivePage
        #expect(Page.htmlState(.loading, step: .normal, rate: .idle) == "loading")
        #expect(Page.htmlState(.missing, step: .normal, rate: .idle) == "missing-param")
        #expect(Page.htmlState(.signedOut, step: .normal, rate: .idle) == "signed-out")
        #expect(Page.htmlState(.notFinished, step: .normal, rate: .idle) == "not-ended")
        #expect(Page.htmlState(.failed, step: .normal, rate: .idle) == "error")
        #expect(Page.htmlState(ready, step: .normal, rate: .idle) == "normal")
        #expect(Page.htmlState(ready, step: .rank, rate: .idle) == "rank")
        #expect(Page.htmlState(ready, step: .share, rate: .thanks) == "share")
        #expect(Page.htmlState(ready, step: .rate, rate: .busy) == "rate")
        #expect(Page.htmlState(ready, step: .rate, rate: .thanks) == "rated")
        #expect(Page.htmlState(ready, step: .rate, rate: .failed(.kept)) == "rate-failed")
        #expect(Page.htmlState(ready, step: .rate, rate: .failed(.blocked)) == "rate-blocked")
        #expect(Page.htmlState(ready, step: .rate, rate: .failed(.denied)) == "rate-denied")
        #expect(Page.htmlState(ready, step: .rate, rate: .failed(.server("内容不合规"))) == "rate-denied")
        // Every state the live page can draw is an approved state.
        let approved = Set(L05Journey.pages.first { $0.id == "journey-settle" }?.states ?? [])
        for state in ["loading", "missing-param", "signed-out", "not-ended", "error", "normal", "rank", "share", "rate", "rated",
                      "rate-failed", "rate-blocked", "rate-denied"] {
            #expect(approved.contains(state), "\(state)")
        }
    }

    @Test func picturesOpenTheirStep() {
        #expect(JourneySettleLivePage.Step.start("live-rank") == .rank)
        #expect(JourneySettleLivePage.Step.start("live-share") == .share)
        #expect(JourneySettleLivePage.Step.start("live-rate-failed") == .rate)
        #expect(JourneySettleLivePage.Step.start("live") == .normal)
        #expect(JourneySettleLivePage.Step.start("normal") == .normal)
        #expect(JourneySettleLivePage.Step.start("missing-param") == .normal)
    }

    @Test func nothingIsFilledIn() {
        let bare = L05SettleContent()
        #expect(JourneySettleLivePage.title(bare) == CheinCopy(zh: "本局", en: "This run"))
        #expect(JourneySettleLivePage.kicker(bare).zh.isEmpty)
        let full = L05SettleContent(title: " 外滩夜行 ", result: .cleared, dateText: "12月10日")
        #expect(JourneySettleLivePage.title(full).zh == "外滩夜行")
        #expect(JourneySettleLivePage.kicker(full).zh == "已通关 · 12月10日")
        #expect(JourneySettleLivePage.kicker(L05SettleContent(dateText: "12月10日")).zh == "12月10日")
    }

    @Test func aDayReadsAsInTheApprovedPage() {
        #expect(L05Day.copy("2026.12.10", thisYear: 2026) == CheinCopy(zh: "12月10日", en: "Dec 10"))
        #expect(L05Day.copy("2026.01.03 09:05", thisYear: 2026) == CheinCopy(zh: "1月3日 09:05", en: "Jan 3 09:05"))
        #expect(L05Day.copy("2025.12.10", thisYear: 2026) == CheinCopy(zh: "2025年12月10日", en: "Dec 10, 2025"))
        // Anything else is shown as it came.
        #expect(L05Day.copy("12月10日", thisYear: 2026)?.zh == "12月10日")
        #expect(L05Day.copy("2026.13.10", thisYear: 2026)?.zh == "2026.13.10")
        #expect(L05Day.copy("  ") == nil)
        #expect(L05Day.short("2026.12.10")?.zh == "12.10")
    }

    @Test func ratingNeedsStarsThenALine() {
        #expect(L05SettleReview(stars: 0, dims: [0, 0, 0], spoiler: false, tags: [], text: "好").missing == .stars)
        #expect(L05SettleReview(stars: 6, dims: [0, 0, 0], spoiler: false, tags: [], text: "好").missing == .stars)
        #expect(L05SettleReview(stars: 4, dims: [4, 4, 4], spoiler: false, tags: [], text: "  \n").missing == .line)
        #expect(L05SettleReview(stars: 4, dims: [4, 4, 4], spoiler: false, tags: ["故事好"], text: "").missing == nil)
        #expect(L05SettleReview(stars: 4, dims: [4, 4, 4], spoiler: false, tags: [], text: "钟楼那站最好").missing == nil)
        #expect(L05SettleReview.textLimit == 500)
    }

    @Test func podiumNeedsTheFirstThreePlaces() {
        func row(_ id: String, _ place: Int?, mine: Bool = false) -> L05SettleRankEntry {
            L05SettleRankEntry(id: id, place: place, name: id, avatarURL: nil, score: "1", mine: mine)
        }
        let full = [row("a", 1), row("b", 2), row("c", 3), row("d", 4, mine: true)]
        let top = L05SettleRankBoard.podium(full)
        #expect(top?.0.id == "a")
        #expect(top?.1.id == "b")
        #expect(top?.2.id == "c")
        #expect(L05SettleRankBoard.podium([row("a", 1), row("b", 2)]) == nil)
        #expect(L05SettleRankBoard.podium([row("a", 1), row("b", nil), row("c", 3)]) == nil)
    }

    @Test func aSharedPlaceKeepsBothPlayers() {
        func row(_ id: String, _ place: Int?) -> L05SettleRankEntry {
            L05SettleRankEntry(id: id, place: place, name: id, avatarURL: nil, score: "1", mine: false)
        }
        let tied = [row("a", 1), row("b", 2), row("c", 3), row("d", 3), row("e", 5)]
        #expect(L05SettleRankBoard.below(tied).map(\.id) == ["d", "e"])
        // No podium: every row is in the list.
        #expect(L05SettleRankBoard.below([row("a", 1), row("b", 1)]).map(\.id) == ["a", "b"])
    }

    // Review 12-24 (ui-1)

    @Test func expiredSignInKeepsThePageAndItsDraft() {
        // Expiry: account 7 goes away while its pages are held.
        #expect(L05SettleAccountChange.decide(old: 7, new: nil, held: true) == .keep)
        // The same person signs in again: the draft stays, the run is read again.
        #expect(L05SettleAccountChange.decide(old: nil, new: 7, held: true) == .readAgain)
        // A real sign-out (the hold is released first), another account, a first sign-in: the page is cleared.
        #expect(L05SettleAccountChange.decide(old: 7, new: nil, held: false) == .clear)
        #expect(L05SettleAccountChange.decide(old: 7, new: 8, held: false) == .clear)
        #expect(L05SettleAccountChange.decide(old: nil, new: 8, held: false) == .clear)
        #expect(L05SettleAccountChange.decide(old: 7, new: 7, held: false) == .keep)
    }

    @Test func aFailedRefreshKeepsTheShownBoard() {
        let rows = [L05SettleRankEntry(id: "a", place: 1, name: "阿青", avatarURL: nil, score: "990", mine: false)]
        let shown = L05SettleRank(tabs: [.everyone, .team], scope: .everyone, period: .all, phase: .ready(rows))
        let last = (key: JourneySettleLivePage.boardKey(shown), entries: rows)
        var now = shown
        now.phase = .loading
        #expect(JourneySettleLivePage.kept(now, last: last) == rows)
        now.phase = .failed
        #expect(JourneySettleLivePage.kept(now, last: last) == rows)
        // A first read that fails keeps nothing: the error box shows.
        #expect(JourneySettleLivePage.kept(now, last: nil) == nil)
        // Another tab or period is another board.
        now.period = .week
        #expect(JourneySettleLivePage.kept(now, last: last) == nil)
        now.period = .all
        now.scope = .team
        #expect(JourneySettleLivePage.kept(now, last: last) == nil)
    }

    @Test func submitIsOffOnlyWhenTheRunCannotBeRated() {
        #expect(JourneySettleLivePage.submitBlocked(.failed(.blocked)))
        #expect(!JourneySettleLivePage.submitBlocked(.failed(.kept)))
        #expect(!JourneySettleLivePage.submitBlocked(.failed(.denied)))
        #expect(!JourneySettleLivePage.submitBlocked(.idle))
        #expect(!JourneySettleLivePage.submitBlocked(.thanks))
    }

    @Test func aShareLinkOnlyForTheRunAndStepItWasAskedOn() {
        final class Run {}
        let first = Run(), second = Run()
        let a = ObjectIdentifier(first), b = ObjectIdentifier(second)
        typealias Page = JourneySettleLivePage
        #expect(Page.shareStillWanted(askedOn: 1, asked: a, now: 1, run: a, step: .share))
        #expect(!Page.shareStillWanted(askedOn: 1, asked: a, now: 2, run: a, step: .share))
        #expect(!Page.shareStillWanted(askedOn: 1, asked: a, now: 1, run: b, step: .share))
        #expect(!Page.shareStillWanted(askedOn: 1, asked: a, now: 1, run: nil, step: .share))
        #expect(!Page.shareStillWanted(askedOn: 1, asked: a, now: 1, run: a, step: .normal))
    }

    @Test func aPullThePlayerLeftSaysNothing() {
        #expect(JourneySettleLivePage.refreshSpeaks(.failed, cancelled: false))
        #expect(!JourneySettleLivePage.refreshSpeaks(.failed, cancelled: true))
        #expect(!JourneySettleLivePage.refreshSpeaks(.cancelled, cancelled: false))
        #expect(!JourneySettleLivePage.refreshSpeaks(.cancelled, cancelled: true))
        #expect(!JourneySettleLivePage.refreshSpeaks(.done, cancelled: false))
        #expect(!JourneySettleLivePage.refreshSpeaks(.signedOut, cancelled: false))
    }

    @Test func theStoryCardIsNeverEmpty() {
        #expect(L05SettleTicket.storyText(L05SettleContent(title: "外滩夜行", rank: 4)).zh == "我在外滩夜行拿了第 4 名")
        // No place: the title stands on the card.
        #expect(L05SettleTicket.storyText(L05SettleContent(title: "外滩夜行")).zh == "外滩夜行")
        #expect(L05SettleTicket.storyText(L05SettleContent(title: "外滩夜行", rank: 0)).zh == "外滩夜行")
        // No title and no place: 本局.
        #expect(L05SettleTicket.storyText(L05SettleContent()) == CheinCopy(zh: "本局", en: "This run"))
    }

    @Test func theTicketCarriesTheMedalAndTheClosingLine() {
        let full = L05SettleContent(title: "外滩夜行", rank: 4, medalName: " 外滩守夜人 ", quote: "灯还亮着。")
        #expect(L05SettleTicket.medalLine(full)?.zh == "外滩守夜人")
        #expect(L05SettleTicket.quoteLine(full)?.zh == "“灯还亮着。”")
        #expect(L05SettleTicket.storySpeech(full).zh == "外滩守夜人，我在外滩夜行拿了第 4 名，“灯还亮着。”")
        // The mini-program cuts the name to 16 characters.
        #expect(L05SettleTicket.medalLine(L05SettleContent(medalName: String(repeating: "印", count: 20)))?.zh.count == 16)
        // Neither sent: neither drawn.
        #expect(L05SettleTicket.medalLine(L05SettleContent(medalName: " ")) == nil)
        #expect(L05SettleTicket.quoteLine(L05SettleContent()) == nil)
        #expect(L05SettleTicket.storySpeech(L05SettleContent(title: "外滩夜行")).zh == "外滩夜行")
    }

    @Test func englishPlaceEndings() {
        let cases: [(Int, String)] = [(1, "st"), (2, "nd"), (3, "rd"), (4, "th"), (11, "th"), (12, "th"), (13, "th"),
                                      (21, "st"), (22, "nd"), (23, "rd"), (101, "st"), (111, "th"), (112, "th")]
        for (n, ending) in cases {
            #expect(L05Ordinal.suffix(n) == ending, "\(n)")
        }
    }

    @Test func onlyAnUnfinishedRunCanBePulledAgain() {
        typealias Page = JourneySettleLivePage
        #expect(Page.waitsForResult(.notFinished))
        // The pull stays while its own read runs.
        #expect(Page.waitsForResult(.loading))
        // The error has its own 重新加载; the others change nothing by reading again.
        #expect(!Page.waitsForResult(.failed))
        #expect(!Page.waitsForResult(.missing))
        #expect(!Page.waitsForResult(.gone))
        #expect(!Page.waitsForResult(.signedOut))
    }

    /// Outside the China market the build has no journey read: the pages say so instead of offering a retry.
    @Test func aBuildWithoutTheReadHasNoRetry() {
        CheinData.reset()
        #expect(!L05JourneyLive.runsClosed)
        CheinData.register(L05JourneySettleData.self, StubSettle())
        #expect(!L05JourneyLive.runsClosed)
        CheinData.register(L05JourneySettleData.self, ClosedSettle())
        #expect(L05JourneyLive.runsClosed)
        CheinData.reset()
        #expect(JourneyPromoPage.failedState("unavailable") == "unavailable")
        #expect(JourneyPromoPage.failedState(L05JourneyNoPermission) == "error")
        #expect(JourneyPromoPage.failedState(L05JourneySignedOut) == "signed-out")
        #expect(JourneyPromoPage.failedState("network") == "error")
        #expect(JourneySettleLivePage.htmlState(.unavailable, step: .normal, rate: .idle) == "error")
    }

    /// A pull whose read fails keeps 这一局还没结束; a first read that fails is still the error page.
    @Test func aFailedPullKeepsTheUnfinishedPage() {
        typealias Page = JourneySettleLivePage
        #expect(Page.shown(.failed, unfinished: true) == .notFinished)
        #expect(Page.shown(.loading, unfinished: true) == .notFinished)
        #expect(Page.shown(.failed, unfinished: false) == .failed)
        #expect(Page.shown(.loading, unfinished: false) == .loading)
        // Every real answer replaces the page.
        let ready = L05SettleLive.ready(L05SettleContent(title: "外滩夜行"))
        for answer in [ready, .signedOut, .gone, .missing, .notFinished] {
            #expect(Page.shown(answer, unfinished: true) == answer)
        }
    }

    @Test func noWayInToABoardThatCannotBeRead() {
        #expect(!JourneySettleLivePage.hasBoard(L05SettleRank()))
        #expect(JourneySettleLivePage.hasBoard(L05SettleRank(tabs: [.everyone], scope: .everyone)))
        #expect(JourneySettleLivePage.hasBoard(L05SettleRank(tabs: [.team], scope: .team)))
    }

    @Test func theBoardNamesWhatItCountsAndItsWeek() {
        #expect(L05SettleRankBoard.basisCopy(.stops) == CheinCopy(zh: "完成节点数", en: "Completed stops"))
        #expect(L05SettleRankBoard.basisCopy(.tasks).zh == "完成任务数")
        let week = L05SettleRankBoard.windowCopy("2026.12.21 – 2026.12.27", thisYear: 2026)
        #expect(week == CheinCopy(zh: "12月21日 – 12月27日", en: "Dec 21 – Dec 27"))
        // A week over the turn of the year names the other one.
        #expect(L05SettleRankBoard.windowCopy("2026.12.28 – 2027.01.03", thisYear: 2027)?.zh == "2026年12月28日 – 1月3日")
        #expect(L05SettleRankBoard.windowCopy(nil) == nil)
        #expect(L05SettleRankBoard.windowCopy(" ") == nil)
    }

    @Test func theReportsBoards() {
        let world = L05SettleRank(tabs: [.everyone, .teams], scope: .world, more: [.world])
        #expect(world.hasPeriod)
        #expect(!L05SettleRank(tabs: [.everyone, .teams], scope: .teams).hasPeriod)
        // The settle has no 更多.
        #expect(L05SettleRank(tabs: [.everyone, .team], scope: .everyone).more.isEmpty)
        #expect(L05SettleRankBoard.tabCopy(.teams) == CheinCopy(zh: "队伍", en: "Teams"))
        #expect(L05SettleRankBoard.tabCopy(.world) == CheinCopy(zh: "世界榜", en: "World board"))
        #expect(L05SettleRankBoard.ownPlaceCopy(2, percent: nil, team: true) == CheinCopy(zh: "我的队伍 · 第 2 名", en: "My team · No. 2"))
        // A provider that knows only the settle opens nothing of its own.
        #expect(StubSettle().l05OpenReportRank(JourneySettleAsk(topicID: "4")) == nil)
    }

    @Test func periodOnlyForEveryone() {
        #expect(L05SettleRank(tabs: [.everyone, .team], scope: .everyone).hasPeriod)
        #expect(!L05SettleRank(tabs: [.everyone, .team], scope: .team).hasPeriod)
        #expect(!L05SettleRank().hasPeriod)
        #expect(L05SettleRankBoard.ownPlaceCopy(57, percent: 12) == CheinCopy(zh: "我 · 第 57 名 · 前 12%", en: "Me · No. 57 · Top 12%"))
        #expect(L05SettleRankBoard.ownPlaceCopy(3, percent: nil).zh == "我 · 第 3 名")
    }
}
