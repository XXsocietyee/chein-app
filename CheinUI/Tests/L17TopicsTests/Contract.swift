import CheinDesign
import Testing
import CheinRoute
@testable import L17Topics

enum L17TopicsContract {
    static let ids = [
        "my-projects",
        "project-detail",
        "info-guide",
        "info-detail",
        "earnings",
        "income-detail",
        "earnings-analysis",
        "template-detail",
        "topic-preview",
        "topic-template-detail",
        "template-shelf",
        "topic-detail",
        "topic-tickets",
        "my-templates"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L17Topics.pages.map(\.id) == L17TopicsContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L17Topics.pages.count == L17TopicsContract.ids.count)
    for page in L17Topics.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func topicPagesReselectTrustedRecordsInTheirOwnCatalogs() {
    #expect(L17Topics.sessionEntry(for: "info-detail") == "info-guide")
    #expect(L17Topics.sessionEntry(for: "project-detail") == "my-projects")
    for id in ["template-detail", "template-shelf", "topic-preview", "topic-template-detail"] {
        #expect(L17Topics.sessionEntry(for: id) == "template-shelf")
    }
    for id in ["topic-detail", "topic-tickets"] {
        #expect(L17Topics.sessionEntry(for: id) == "topic-list")
    }
    #expect(L17Topics.sessionEntry(for: "topic-detail?id=3") == nil)
    #expect(L17Topics.sessionEntry(for: "my-templates") == nil)
}

@Test func templateDetailKeepsThePushIDAndDoesNotFallBackToSampleG1WhenLive() {
    #expect(L17Live.gameID(params: ["id": "42"], handoff: "g1", samplesAllowed: false) == "42")
    #expect(L17Live.gameID(params: [:], handoff: "live-9", samplesAllowed: false) == "live-9")
    #expect(L17Live.gameID(params: [:], handoff: nil, samplesAllowed: false) == nil)
    #expect(L17Live.gameID(params: [:], handoff: nil, samplesAllowed: true) == "g1")
}

@Test func liveTemplateStatsUseServerValuesAndOmitAMissingRating() {
    let withRating = L17Live.stats(uses: 12, minutes: 35, rating: "4.8", live: true)
    #expect(withRating.map(\.value) == ["12", "4.8", "35 分钟"])
    let missingRating = L17Live.stats(uses: 0, minutes: 0, rating: nil, live: true)
    #expect(missingRating.map(\.value) == ["0", "0 分钟"])
    #expect(!missingRating.contains(where: { $0.value == "4.6" || $0.value == "1280" }))
    let livePlaceholder = L17Live.stats(uses: 0, minutes: 0, rating: nil, live: true)
    #expect(livePlaceholder.map(\.value) == ["0", "0 分钟"])
}

@Test func liveGameMappingKeepsServerMinutesAndRating() {
    let live = L17LiveGame(id: 7, title: "Night walk", summary: "Look around", minutes: 35, players: "1-4 人", difficulty: "简单", uses: 12, rating: "4.8")
    let game = L17Live.game(live, samples: [], id: "42")
    #expect(game.minutes == 35)
    #expect(game.uses == 12)
    #expect(game.rating == "4.8")
    #expect(game.short.zh == "Look around")
}

@MainActor @Test func shelfKeepsGamesOnlyTheServerLists() {
    // The server lists one curated game and one new game: both are on the shelf, the curated one first.
    let curated: L17Game = L17Data.sampleShelfGames[0]
    let known = L17LiveGame(id: 31, title: curated.title.zh, summary: "", minutes: 0, players: "", difficulty: "", uses: 5)
    let fresh = L17LiveGame(id: 77, title: "新玩法", summary: "Look around", minutes: 20, players: "", difficulty: "", uses: 2)
    let rows: [L17Game] = L17Live.shelf([fresh, known], samples: L17Data.sampleShelfGames)
    #expect(rows.map(\.id) == [curated.id, "live-77"])
    #expect(rows[1].title.zh == "新玩法")
    #expect(L17Live.serverID(rows[1].id) == 77)
    // Only new games: the shelf is not empty.
    #expect(L17Live.shelf([fresh], samples: L17Data.sampleShelfGames).count == 1)
}

@Test func templateApplyLinkCarriesTheLibraryID() {
    // Live: 应用 sends the library id the page read, never the lane or shelf id.
    #expect(L17TemplateDetail.sourceParam(live: true, serverID: 12, gameID: "live-12", own: false) == "12")
    #expect(L17TemplateDetail.sourceParam(live: true, serverID: 31, gameID: "g2", own: false) == "31")
    #expect(L17TemplateDetail.sourceParam(live: true, serverID: nil, gameID: "g2", own: false) == nil)
    #expect(L17TemplateDetail.sourceParam(live: true, serverID: 0, gameID: "g2", own: false) == nil)
    // My own template's number is a member-template id: never an adoption source.
    #expect(L17TemplateDetail.sourceParam(live: true, serverID: 12, gameID: "live-template-12", own: true) == nil)
    // Previews keep the shelf id.
    #expect(L17TemplateDetail.sourceParam(live: false, serverID: nil, gameID: "g2", own: false) == "g2")
}

@Test func topicReportSaysWhatTheServerAnswered() {
    // Sent and accepted.
    #expect(L17TdReportText.of(.done) == L17TdReportText.done)
    // Sent, no answer: not confirmed, never failed or done.
    #expect(L17TdReportText.of(.unconfirmed).zh == "暂时无法确认提交结果")
    // Refused with a Chinese sentence: the Chinese page keeps it, the English page has our own line.
    let refused: CheinCopy = L17TdReportText.of(.failed(message: "你已经举报过该内容"))
    #expect(refused.zh == "你已经举报过该内容")
    #expect(refused.en == L17TdReportText.refused.en)
    // Refused with English or a raw error: our own line on both pages.
    #expect(L17TdReportText.of(.failed(message: "Already reported")) == L17TdReportText.refused)
    #expect(L17TdReportText.of(.failed(message: "java.lang.NullPointerException")) == L17TdReportText.refused)
    #expect(L17TdReportText.of(.failed(message: nil)) == L17TdReportText.refused)
}

@Test func themeUseOpensTheServersDraft() {
    // The server made the draft: the editor opens on it, never on an empty form.
    #expect(L17ThemeUse.step(.copied(topicID: 901)) == .open(["topicId": "901"]))
    // Signed out: sign in first, nothing was sent.
    #expect(L17ThemeUse.step(.signIn) == .signIn)
    // The same copy is still on its way: nothing more happens.
    #expect(L17ThemeUse.step(.busy) == .wait)
    // No answer: not confirmed, never done or failed.
    #expect(L17ThemeUse.step(.unconfirmed) == .say(L17ThemeUse.unconfirmed))
    // A Chinese refusal stays on the Chinese page; the English page and a raw error get our own line.
    #expect(L17ThemeUse.step(.refused(message: "该主题不是可用模板")) == .say(CheinCopy(zh: "该主题不是可用模板", en: L17ThemeUse.refused.en)))
    #expect(L17ThemeUse.step(.refused(message: "NullPointerException")) == .say(L17ThemeUse.refused))
    #expect(L17ThemeUse.step(.refused(message: nil)) == .say(L17ThemeUse.refused))
}
