import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

/// Library templates and own templates have separate numbers: library 12 (`api/template/info`) and my own member
/// template 12 (`api/template/myinfo`) are two templates. Each test uses both.
@MainActor private final class Reads: L17TopicsData {
    var l17SignedIn = true
    var asked: [(id: Int, own: Bool)] = []

    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> {
        asked.append((id, own))
        let title: String = own ? "我的门牌观察" : "细节观察"
        return .loaded(L17LiveGame(id: id, title: title, summary: "", minutes: own ? 25 : 20, players: "", difficulty: "", uses: own ? 3 : 1280,
                                   rules: [own ? "读门牌上的年份" : "找到指定细节"]))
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

@MainActor @Test func anOwnPageReadsTheMemberTemplateAndALibraryPageTheLibrary() async {
    let reads = Reads()
    L17LiveCache.games["live-12"] = nil
    L17LiveCache.games["live-template-12"] = nil
    L17LiveCache.gameDetails["live-12"] = nil
    L17LiveCache.gameDetails["live-template-12"] = nil
    // A 我的模板 row put my own template 12 there.
    let own: (kind: String, id: Int) = ("template", 12)
    let mine = await L17TemplateDetail.read(gameID: "live-template-12", ownRef: own, shelfID: nil, provider: reads)
    let library = await L17TemplateDetail.read(gameID: "live-12", ownRef: nil, shelfID: nil, provider: reads)
    #expect(mine != nil && library != nil)
    #expect(reads.asked.map { $0.id } == [12, 12])
    #expect(reads.asked.map { $0.own } == [true, false])
    // Two cache entries, two templates.
    #expect(L17LiveCache.games["live-template-12"]?.title.zh == "我的门牌观察")
    #expect(L17LiveCache.games["live-12"]?.title.zh == "细节观察")
    // The sections too: my own template never shows those of library template 12.
    #expect(L17LiveCache.gameDetails["live-template-12"]?.rules.map { $0.zh } == ["读门牌上的年份"])
    #expect(L17LiveCache.gameDetails["live-12"]?.rules.map { $0.zh } == ["找到指定细节"])
}

@Test func onlyARowMakesAPageOwn() {
    let own: (kind: String, id: Int) = ("template", 12)
    #expect(L17TemplateDetail.liveRead(gameID: "live-template-12", ownRef: own, shelfID: nil)?.own == true)
    // An id that arrives by link has no row behind it: a library read.
    let byLink = L17TemplateDetail.liveRead(gameID: "live-template-12", ownRef: nil, shelfID: nil)
    #expect(byLink?.id == 12 && byLink?.own == false)
    // A topic ref is not a template of mine.
    #expect(L17TemplateDetail.liveRead(gameID: "live-12", ownRef: ("topic", 12), shelfID: nil)?.own == false)
    #expect(L17TemplateDetail.liveRead(gameID: "g2", ownRef: nil, shelfID: 31)?.id == 31)
    #expect(L17TemplateDetail.liveRead(gameID: "g2", ownRef: nil, shelfID: nil) == nil)
}

@MainActor @Test func aTakenDownRowOpensWithRelist() {
    // 已下架 opens off-shelf (管理 offers 重新上架), 未通过 as not approved, the rest as mine.
    #expect(L17Live.ownTemplateState("offline") == "off-shelf")
    #expect(L17Live.ownTemplateState("rejected") == "rejected")
    #expect(L17Live.ownTemplateState("running") == "mine")
    #expect(L17Live.ownTemplateState(nil) == "mine")
    L17LiveCache.games["live-template-77"] = nil
    let laneID = L17Live.openOwnTemplate(id: 77, title: CheinCopy(zh: "门牌上的年份", en: "门牌上的年份"))
    #expect(laneID == "live-template-77")
    #expect(L17LiveCache.projectRefs[laneID]?.kind == "template" && L17LiveCache.projectRefs[laneID]?.id == 77)
    // The row's title is drawn without numbers the read did not give.
    #expect(L17LiveCache.games[laneID]?.title.zh == "门牌上的年份")
    #expect(L17LiveCache.gameSeeds.contains(laneID))
}

@Test func eachCopyFailureHasItsOwnLine() {
    let lines: [CheinCopy?] = [L17TemplateCopyResult.sourceUnavailable, .rejected, .unconfirmed].map { L17TemplateDetail.copyFailure($0) }
    #expect(lines.allSatisfy { $0 != nil })
    #expect(Set(lines.compactMap { $0?.zh }).count == 3)
    #expect(lines[0]?.zh == "复制失败，请重试")
    #expect(lines[2]?.zh == "结果未确认，请到我的项目查看")
    #expect(L17TemplateDetail.copyFailure(.copied(id: 640)) == nil)
}
