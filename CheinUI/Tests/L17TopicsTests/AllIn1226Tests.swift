import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

// All-in 12-26 (tests2): behaviour of the L17 pages that had no test yet. Navigation of the page session, what a
// sheet opens while live, the template read's load states, and how live answers reach the lane cache that topic-detail,
// topic-template-detail, template-shelf and the merchant links read. No global provider is registered here.

/// Records every template read; answers what the test scripted (nil: no answer, `.failed`).
@MainActor private final class AllIn17Reads: L17TopicsData {
    var l17SignedIn: Bool = true
    var answer: CheinLoad<L17LiveGame> = .failed(message: "offline")
    private(set) var asked: [(id: Int, own: Bool)] = []

    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> {
        asked.append((id, own))
        return answer
    }

    func l17Earnings() async -> CheinLoad<L17LiveEarnings> { .empty }
    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> { .empty }
    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> { .empty }
    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> { .empty }
    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> { .empty }
    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> { .empty }
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult { .unavailable }
    func l17Topics() async -> CheinLoad<[L17LiveTopic]> { .empty }
    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> { .empty }
    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> { .empty }
}

private func allIn17Game(_ id: String, _ title: String, minutes: Int, uses: Int) -> L17Game {
    L17Game(id: id, title: CheinCopy(zh: title, en: title), short: CheinCopy(zh: "", en: ""), group: "city", minutes: minutes,
            people: CheinCopy(zh: "", en: ""), difficulty: CheinCopy(zh: "", en: ""), uses: uses, symbol: "eye")
}

private func allIn17Theme(_ id: String, _ key: String, minutes: Int, chapters: Int) -> L17Theme {
    L17Theme(id: id, key: key, title: CheinCopy(zh: key, en: key), subtitle: CheinCopy(zh: "", en: ""),
             kind: CheinCopy(zh: "城市定向", en: "City Orienteering"), productType: 1, minutes: minutes, chapters: chapters, games: 3,
             author: CheinCopy(zh: "城瘾", en: "Chein"), official: true, symbol: "map")
}

private func allIn17Topic(id: Int, minutes: Int = 0, place: String = "", chapters: [L17LiveChapter] = [],
                          soldOut: Bool = false, ended: Bool = false, signedUp: Bool = false) -> L17LiveTopic {
    L17LiveTopic(id: id, title: "外滩钟声", subtitle: "", productType: 1, price: 39, minutes: minutes, stops: 3, sold: 0, rating: 0,
                 author: "", place: place, chapters: chapters, soldOut: soldOut, ended: ended, signedUp: signedUp)
}

// MARK: - Page session: what a tap opens

@Test func aPushCarriesItsParamsAndAPlainPushCarriesNone() {
    var session = L17Session(pageState: "normal")
    session.go("topic-detail", params: ["id": "12"], state: "applied")
    #expect(session.destination == CheinLink.to("topic-detail"))
    #expect(session.destinationParams == ["id": "12"])
    #expect(session.destinationState == "applied")
    // The next push without params never reuses the last one's id or state.
    session.go("login")
    #expect(session.destination == CheinLink.to("login"))
    #expect(session.destinationParams.isEmpty)
    #expect(session.destinationState == "normal")
}

@Test func backClosesTheOpenSheetAndPopsOnce() {
    var session = L17Session(pageState: "normal")
    session.show(.buy)
    session.back()
    #expect(session.presented == nil)
    #expect(session.backTick == 1)
}

@Test func aConfirmedDialogIsPickedOnceAndASecondTapDoesNothing() {
    var session = L17Session(pageState: "normal")
    session.show(.buy)
    let dialog = L17Dialog(title: L17Copy("取消活动", "Cancel event"), message: L17Copy("", ""),
                           confirmTitle: L17Copy("确认", "Confirm"), destructive: true, confirmID: "cancel-activity")
    session.ask(dialog)
    // A dialog closes the sheet under it.
    #expect(session.presented == nil)
    session.confirmDialog()
    session.confirmDialog()
    #expect(session.dialogPick == "cancel-activity")
    #expect(session.dialogTick == 1)
    #expect(session.dialog == nil)
}

@Test func aSheetReplacesTheDialogAndAMenuPickClosesTheMenu() {
    var session = L17Session(pageState: "normal")
    session.ask(L17Dialog(title: L17Copy("删除", "Delete"), message: L17Copy("", ""), confirmTitle: L17Copy("删除", "Delete"), confirmID: "delete"))
    let menu = L17Menu(id: "more", title: nil, items: [L17MenuItem(id: "delete", title: L17Copy("删除", "Delete"), destructive: true)])
    session.show(.menu(menu))
    #expect(session.dialog == nil)
    #expect(session.presented == .menu(menu))
    session.pickMenu("delete")
    #expect(session.presented == nil)
    #expect(session.menuPick == "delete")
    #expect(session.menuTick == 1)
    // Nothing was confirmed by picking the row.
    #expect(session.dialogTick == 0)
}

@Test func everyNoticeCountsAndOnlyItsOwnHapticPlays() {
    var session = L17Session(pageState: "normal")
    session.report(L17Copy("复制失败，请重试", "Couldn't copy. Please try again"), haptic: .error)
    #expect(session.noticeTick == 1)
    #expect(session.noticeHaptic == .error)
    // The same line again is a new notice; a plain notice never replays the last haptic.
    session.report(L17Copy("复制失败，请重试", "Couldn't copy. Please try again"))
    #expect(session.noticeTick == 2)
    #expect(session.noticeHaptic == nil)
}

@Test func infoDetailReadsTheArticleOfItsLink() {
    #expect(L17Session(pageState: "normal", params: ["id": "info-12"]).docID == "info-12")
    #expect(L17Session(pageState: "normal", params: ["id": "12"]).docID == "12")
    // Without a pushed id it reads the article the guide handed over.
    #expect(L17Session(pageState: "normal").docID == L17Handoff.docID)
}

@Test func sheetsWithoutALiveReadAreTheOnlySampleOnlyOnes() {
    let sampleOnly: [L17Presented] = [.appeal("p1"), .clubs, .merchants, .customers, .broadcast, .qr, .receiver, .reviews("g1"), .guests]
    #expect(sampleOnly.allSatisfy { $0.sampleOnly })
    // The topic-detail sheets and the live QR / share keep their real content while live.
    let live: [L17Presented] = [.buy, .sessionPick, .checkout, .vote, .prep, .photo, .loginHint, .report, .allTags,
                                .qrLink("https://example.invalid/t?id=12"), .share("外滩钟声"), .preview("t1"), .viewer("cover"), .audit("p1")]
    #expect(live.allSatisfy { !$0.sampleOnly })
}

// MARK: - template-detail read

@MainActor @Test func aTemplatePageWithoutAServerIdSendsNoRead() async {
    let reads = AllIn17Reads()
    let none = await L17TemplateDetail.read(gameID: "g2", ownRef: nil, shelfID: nil, provider: reads)
    #expect(none == nil)
    // A topic ref is no template of mine, and a sample id has no library number either.
    let topicRef: (kind: String, id: Int) = ("topic", 0)
    let stillNone = await L17TemplateDetail.read(gameID: "g2", ownRef: topicRef, shelfID: 0, provider: reads)
    #expect(stillNone == nil)
    #expect(reads.asked.isEmpty)
}

@MainActor @Test func aFailedOrRefusedTemplateReadKeepsWhatThePageShows() async {
    let reads = AllIn17Reads()
    let laneID = "live-981201"
    L17LiveCache.games[laneID] = allIn17Game(laneID, "细节观察", minutes: 20, uses: 1280)
    L17LiveCache.gameDetails[laneID] = nil
    defer { L17LiveCache.games[laneID] = nil }

    reads.answer = .failed(message: "timeout")
    let lost = await L17TemplateDetail.read(gameID: laneID, ownRef: nil, shelfID: nil, provider: reads)
    if case .failed = lost {} else { Issue.record("a lost answer is handed to the page as failed") }
    reads.answer = .empty
    let refused = await L17TemplateDetail.read(gameID: laneID, ownRef: nil, shelfID: nil, provider: reads)
    if case .empty = refused {} else { Issue.record("a refusal is handed to the page as empty") }

    // One read per load, by the library id; neither answer wipes or rewrites the earlier read.
    #expect(reads.asked.map { $0.id } == [981201, 981201])
    #expect(reads.asked.allSatisfy { !$0.own })
    #expect(L17LiveCache.games[laneID]?.title.zh == "细节观察")
    #expect(L17LiveCache.games[laneID]?.uses == 1280)
    #expect(L17LiveCache.gameDetails[laneID] == nil)
}

@Test func liveTemplateSectionsShowOnlyWhatTheServerSent() {
    let live = L17LiveGame(id: 5, title: "细节观察", summary: "找到细节", minutes: 20, players: "", difficulty: "", uses: 0, rating: nil,
                           rules: ["找到指定细节", "  ", ""], method: nil, question: "   ",
                           scenes: ["公园", " ", "老街"], scenesEN: ["Park"], materials: ["", "手机"])
    let detail = L17Live.detail(live)
    #expect(detail.rules.map { $0.zh } == ["找到指定细节"])
    #expect(detail.materials.map { $0.zh } == ["手机"])
    // A blank question is no question; no method name is drawn without one.
    #expect(detail.question == nil)
    #expect(detail.methodName.zh.isEmpty)
    // A scene without its English name shows the server value, a blank scene is left out.
    #expect(detail.scenes == [L17Copy("公园", "Park"), L17Copy("老街", "老街")])
    #expect(detail.rating.isEmpty)
}

// MARK: - template-shelf and topic-template-detail mapping

@MainActor @Test func theShelfListsCuratedGamesInShelfOrderThenServerOnlyGames() {
    let samples: [L17Game] = [allIn17Game("s-981301", "今晚的暗号", minutes: 10, uses: 0),
                              allIn17Game("s-981302", "拍下这一刻", minutes: 15, uses: 0),
                              allIn17Game("s-981303", "街角谜题", minutes: 15, uses: 0)]
    let live: [L17LiveGame] = [
        L17LiveGame(id: 981312, title: "拍下这一刻", summary: "", minutes: 25, players: "", difficulty: "", uses: 7),
        L17LiveGame(id: 981311, title: "今晚的暗号", summary: "", minutes: 0, players: "", difficulty: "", uses: 3),
        L17LiveGame(id: 981319, title: "只在服务器上", summary: "", minutes: 30, players: "", difficulty: "", uses: 1)
    ]
    let rows = L17Live.shelf(live, samples: samples)
    #expect(rows.map(\.id) == ["s-981301", "s-981302", "live-981319"])
    // Use counts are the server's; a missing duration keeps the curated one.
    #expect(rows.map(\.uses) == [3, 7, 1])
    #expect(rows.map(\.minutes) == [10, 25, 30])
    // A tap on a curated card reads the server template behind it.
    #expect(L17LiveCache.gameServerIDs["s-981301"] == 981311)
    #expect(L17LiveCache.gameServerIDs["s-981303"] == nil)
}

@MainActor @Test func serverOnlyThemesFollowTheCuratedOnesWithTheirOwnKind() {
    let samples: [L17Theme] = [allIn17Theme("st-981401", "外滩秘宝-981401", minutes: 150, chapters: 3),
                               allIn17Theme("st-981402", "未上架-981402", minutes: 90, chapters: 2)]
    let live: [L17LiveTheme] = [
        L17LiveTheme(id: 981421, name: "城市新线-981421", subtitle: "新", productType: 2, minutes: 60, chapters: 4, games: 4),
        L17LiveTheme(id: 981411, name: "外滩秘宝-981401", subtitle: "", productType: 1, minutes: 0, chapters: 5, games: 0),
        L17LiveTheme(id: 981422, name: "定向-981422", subtitle: "", productType: 1, minutes: 30, chapters: 1, games: 1)
    ]
    let rows = L17Live.themes(live, samples: samples)
    #expect(rows.map(\.id) == ["st-981401", "live-981421", "live-981422"])
    // The curated theme keeps its copy and duration, takes the server's chapter count.
    #expect(rows[0].minutes == 150)
    #expect(rows[0].chapters == 5)
    #expect(rows[0].games == 3)
    #expect(L17Live.themeServerID("st-981401") == 981411)
    #expect(L17Live.themeServerID("st-981402") == nil)
    // A server-only theme: free explore unless the server says city orienteering.
    #expect(rows[1].productType == 2 && rows[1].kind.zh == "自由探索")
    #expect(rows[2].productType == 1 && rows[2].kind.zh == "城市定向")
    #expect(L17Live.themeServerID(rows[1].id) == 981421)
}

// MARK: - topic-detail / topic-tickets lane cache

@MainActor @Test func aTopicsStateFollowsItsLatestReadAndNeverSticks() {
    let laneID = "live-981501"
    L17Live.remember(allIn17Topic(id: 981501, soldOut: true, signedUp: true))
    // Holding a ticket wins over sold out.
    #expect(L17LiveCache.topicStates[laneID] == "applied")
    L17Live.remember(allIn17Topic(id: 981501, soldOut: true))
    #expect(L17LiveCache.topicStates[laneID] == "sold-out")
    L17Live.remember(allIn17Topic(id: 981501, ended: true))
    #expect(L17LiveCache.topicStates[laneID] == "ended")
    // A later read with seats again opens the page normally.
    L17Live.remember(allIn17Topic(id: 981501))
    #expect(L17LiveCache.topicStates[laneID] == nil)
}

@MainActor @Test func soldOutSessionsLeaveFreeSelfPlayOpen() {
    let laneID = "live-981502"
    let free = L17LiveTopic(id: 981502, title: "外滩钟声", subtitle: "", productType: 1, price: 0, minutes: 0, stops: 3, sold: 0,
                            rating: 0, author: "", place: "", chapters: [], soldOut: true, ended: false, signedUp: false,
                            selfPlayPrice: 0)
    L17Live.remember(free, detail: true)
    // Self-play has its own server quota: the page keeps 免费开玩, not 已售罄.
    #expect(L17LiveCache.topicStates[laneID] == nil)
    #expect(L17Live.offersFreeSelfPlay(laneID))
    let paid = L17LiveTopic(id: 981502, title: "外滩钟声", subtitle: "", productType: 1, price: 39, minutes: 0, stops: 3, sold: 0,
                            rating: 0, author: "", place: "", chapters: [], soldOut: true, ended: false, signedUp: false,
                            selfPlayPrice: 39)
    L17Live.remember(paid, detail: true)
    #expect(L17LiveCache.topicStates[laneID] == "sold-out")
    let ended = L17LiveTopic(id: 981502, title: "外滩钟声", subtitle: "", productType: 1, price: 0, minutes: 0, stops: 3, sold: 0,
                             rating: 0, author: "", place: "", chapters: [], soldOut: true, ended: true, signedUp: false,
                             selfPlayPrice: 0)
    L17Live.remember(ended, detail: true)
    #expect(L17LiveCache.topicStates[laneID] == "ended")
}

@MainActor @Test func aLiveTopicShowsItsCityHoursAndOnlyChaptersWithStops() {
    let stop = L17LiveStop(name: "钟楼", address: "外滩", game: "细节观察", minutes: 10, nodeID: 77)
    let chapters: [L17LiveChapter] = [L17LiveChapter(id: 1, title: "第一章", story: "", stops: [stop]),
                                      L17LiveChapter(id: 2, title: "空章", story: "", stops: [])]
    let topic = L17Live.remember(allIn17Topic(id: 981601, minutes: 61, place: "上海市黄浦区外滩钟楼广场", chapters: chapters))
    #expect(topic.id == "live-981601")
    #expect(topic.city.zh == "上海")
    #expect(topic.hours == 2)
    #expect(L17Live.topic(allIn17Topic(id: 981602, minutes: 0)).hours == 1)
    // An address without a city stays as sent.
    #expect(L17Live.city(" 外滩钟楼 ") == "外滩钟楼")
    let kept: [L17Chapter] = L17LiveCache.chapters["live-981601"] ?? []
    #expect(kept.map(\.id) == ["live-981601-ch1"])
    #expect(kept.first?.nodes.first?.serverNodeID == 77)
}

@MainActor @Test func merchantLinksCarryOnlyRealServerIds() {
    // A sample topic sends nothing: the merchant page shows its missing-param state.
    #expect(L17LiveCache.merchantParams(topicLaneID: "t1").isEmpty)
    #expect(L17LiveCache.merchantParams(topicLaneID: nil).isEmpty)
    L17Live.remember(allIn17Topic(id: 981701))
    #expect(L17LiveCache.merchantParams(topicLaneID: "live-981701") == ["topicId": "981701"])
    let node = L17Node(id: "n1", name: L17Copy("钟楼", "Clock tower"), address: L17Copy("", ""), game: L17Copy("", ""),
                       gameID: "", minutes: 10, symbol: "mappin", serverNodeID: 55)
    #expect(L17LiveCache.merchantParams(topicLaneID: "live-981701", node: node) == ["topicId": "981701", "nodeId": "55"])
    var sampleNode = node
    sampleNode.serverNodeID = 0
    #expect(L17LiveCache.merchantParams(topicLaneID: "live-981701", node: sampleNode) == ["topicId": "981701"])
    // My own template is no topic: no merchant link; my own topic row is one.
    L17LiveCache.projectRefs["live-template-981702"] = ("template", 981702)
    L17LiveCache.projectRefs["live-topic-981703"] = ("topic", 981703)
    defer {
        L17LiveCache.projectRefs["live-template-981702"] = nil
        L17LiveCache.projectRefs["live-topic-981703"] = nil
    }
    #expect(L17LiveCache.merchantParams(topicLaneID: "live-template-981702").isEmpty)
    #expect(L17LiveCache.merchantParams(topicLaneID: "live-topic-981703") == ["topicId": "981703"])
}

@Test func otherPagesReceiveTheServerIdAndNeverAZeroOrForeignOne() {
    #expect(L17LiveCache.wireID("live-12") == "12")
    #expect(L17LiveCache.wireID("live-topic-12") == "12")
    #expect(L17LiveCache.wireID("t1") == "t1")
    #expect(L17LiveCache.wireID("live-x") == "live-x")
    #expect(L17Live.serverID("live-topic-12") == 12)
    #expect(L17Live.serverID("0") == nil)
    #expect(L17Live.serverID("-3") == nil)
    #expect(L17Live.serverID("live-0") == nil)
    // Only the lane's own `live-` ids are read; another form is no server id.
    #expect(L17Live.serverID("topic-12") == nil)
    #expect(L17Live.serverID(nil) == nil)
}

// themes 13 (12-26): 举报 of a play template is drawn live only for a library template the app can report.
@MainActor @Test func templateReportOnlyForALiveLibraryTemplateWithTheSheet() {
    #expect(L17TemplateReport.offered(live: true, libraryID: "12", mine: false, hasProvider: true))
    // My own template, no sheet behind it, a preview, or no library id: no 举报 row.
    #expect(!L17TemplateReport.offered(live: true, libraryID: "12", mine: true, hasProvider: true))
    #expect(!L17TemplateReport.offered(live: true, libraryID: "12", mine: false, hasProvider: false))
    #expect(!L17TemplateReport.offered(live: false, libraryID: "12", mine: false, hasProvider: true))
    #expect(!L17TemplateReport.offered(live: true, libraryID: nil, mine: false, hasProvider: true))
    #expect(!L17TemplateReport.offered(live: true, libraryID: "0", mine: false, hasProvider: true))
    #expect(!L17TemplateReport.offered(live: true, libraryID: "tpl-1", mine: false, hasProvider: true))
}

// themes 13: a write of my own template that the server did not answer "done" is decided by my list read again.
@Test func ownTemplateWriteReadsBackTheMatchingState() {
    #expect(L17TemplateDetail.rereadPrefix(.deleteTemplate(id: 5)) == "confirm-delete-template-")
    #expect(L17TemplateDetail.rereadPrefix(.setTemplateLibrary(id: 5, published: true)) == "live-on-")
    #expect(L17TemplateDetail.rereadPrefix(.setTemplateLibrary(id: 5, published: false)) == "confirm-off-")
    let done = L17Copy("已删除", "Deleted")
    // Lost answer, row gone: done. Refused, row still there: the server's Chinese sentence, our English line.
    #expect(L17ProjWrite.verdict(.failed(message: ""), reread: .arrived, done: done) == done)
    let refused = L17ProjWrite.verdict(.failed(message: "模板已被引用，无法删除"), reread: .unchanged, done: done)
    #expect(refused.zh == "模板已被引用，无法删除")
    #expect(refused.en == "Couldn't finish. Please try again")
    // No list either: not confirmed, never failed or done.
    #expect(L17ProjWrite.verdict(.failed(message: "timeout"), reread: .failed, done: done).en == "Result not confirmed")
}

// themes 13: a live template's player count reads in English on the English page; Chinese stays as sent.
@Test func livePlayerCountHasAnEnglishForm() {
    #expect(L17Live.people("1-4人") == L17Copy("1-4人", "1-4 players"))
    #expect(L17Live.people("4 人") == L17Copy("4 人", "4 players"))
    #expect(L17Live.people("1") == L17Copy("1", "1 player"))
    #expect(L17Live.people("2-6") == L17Copy("2-6", "2-6 players"))
    // Not a count: as sent in both.
    #expect(L17Live.people("不限") == L17Copy("不限", "不限"))
    #expect(L17Live.people("人") == L17Copy("人", "人"))
}
