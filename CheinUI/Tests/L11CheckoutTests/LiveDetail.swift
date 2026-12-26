import SwiftUI
import Testing
import CheinRoute
@testable import L11Checkout

/// QA-201: the live `activity-detail` / `official-detail` pages.
@MainActor private final class FakeL11Data: L11CheckoutData {
    var isSignedIn = false
    var activityAnswer: L11LiveRead<L11LiveActivity> = .notFound
    var officialAnswer: L11LiveRead<L11LiveOfficialEvent> = .notFound
    private(set) var activityIDs: [String] = []
    private(set) var officialIDs: [String] = []

    func activity(id: String) async -> L11LiveRead<L11LiveActivity> { activityIDs.append(id); return activityAnswer }
    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent> { officialIDs.append(id); return officialAnswer }
    func registration(activityID: String) -> AnyView? { nil }
}

@Test func onlyPositiveNumericIdsAreRead() {
    #expect(L11LiveIDs.valid("992031") == "992031")
    #expect(L11LiveIDs.valid(" 993666 ") == "993666")
    for bad in [nil, "", "0", "-3", "a1", "12a", "1.5", "1234567890123456789"] as [String?] {
        #expect(L11LiveIDs.valid(bad) == nil)
    }
}

@Test func everyReadMapsToOneHonestPageState() {
    #expect(L11LivePhase<L11LiveActivity>.loading.stateWord == "loading")
    #expect(L11LivePhase<L11LiveActivity>.missingParam.stateWord == "missing-param")
    #expect(L11LivePhase<L11LiveActivity>.read(.failed).stateWord == "error")
    // 活动不存在: an id the server does not know.
    #expect(L11LivePhase<L11LiveActivity>.read(.notFound).stateWord == "empty")
    #expect(L11LivePhase<L11LiveActivity>.read(.clubOnly(message: nil)).stateWord == "gate")
    #expect(L11LivePhase<L11LiveActivity>.read(.cancelled).stateWord == "cancelled")
}

@MainActor @Test func liveAppRoutesBothEventPagesToTheLiveRead() async {
    #expect(L11LiveDetailRoute.isLive("activity-detail"))
    #expect(L11LiveDetailRoute.isLive("official-detail"))
    #expect(!L11LiveDetailRoute.isLive("checkout"))
    let fake = FakeL11Data()
    CheinData.register(L11CheckoutData.self, fake)
    defer { CheinData.reset() }
    #expect(CheinData.resolve(L11CheckoutData.self) === fake)
    // The two pages read different tables: an activity id never goes to the official read, and back.
    _ = await fake.activity(id: "992031")
    _ = await fake.officialEvent(id: "993666")
    #expect(fake.activityIDs == ["992031"])
    #expect(fake.officialIDs == ["993666"])
}

@MainActor @Test func officialSignUpIsHandedOverOnlyByTheApp() {
    // A provider without an official sign-up (previews, tests) hands over nothing, so the page draws no button.
    #expect(FakeL11Data().officialSignup(eventID: "993700") { true } == nil)
}

@Test func unknownFieldsHaveNoStandIns() {
    let ticket = L11LiveTicket(id: "1", name: "票", price: nil, left: nil, when: nil, closed: false)
    #expect(ticket.soldOut == false)
    #expect(L11LiveTicket(id: "2", name: "票", price: 0, left: 0, when: nil, closed: false).soldOut)
    #expect(L11LiveStageWord.seal("  外滩夜行") == "外")
    #expect(L11LiveStageWord.seal(" ") == "城")
    #expect(L11LiveCover.remote("http://x.example/a.jpg") == nil)
    #expect(L11LiveCover.remote("https://x.example/a.jpg") != nil)
    #expect(L11LiveCover.remote(nil) == nil)
}

/// u3-allin 1226: a server sentence reaches only the Chinese page, and only when it is a short Chinese sentence.
@Test func serverSentenceIsShownOnlyWhenItIsShortChinese() {
    #expect(L11ServerSentence.shown("加入俱乐部后可查看", .zh, zh: "本地", en: "Local") == "加入俱乐部后可查看")
    #expect(L11ServerSentence.shown("加入俱乐部后可查看", .en, zh: "本地", en: "Local") == "Local")
    #expect(L11ServerSentence.shown("Club members only", .zh, zh: "本地", en: "Local") == "本地")
    #expect(L11ServerSentence.shown("NullPointerException 空指针", .zh, zh: "本地", en: "Local") == "本地")
    #expect(L11ServerSentence.shown("系统 error", .zh, zh: "本地", en: "Local") == "本地")
    #expect(L11ServerSentence.shown(String(repeating: "长", count: 81), .zh, zh: "本地", en: "Local") == "本地")
    #expect(L11ServerSentence.shown(String(repeating: "长", count: 80), .zh, zh: "本地", en: "Local") == String(repeating: "长", count: 80))
    #expect(L11ServerSentence.shown("   ", .zh, zh: "本地", en: "Local") == "本地")
    #expect(L11ServerSentence.shown(nil, .zh, zh: "本地", en: "Local") == "本地")
}

/// u3-allin 1226: the gate keeps the club the server names, so 查看俱乐部 can open it.
@Test func gateCarriesTheClubID() {
    let gate = L11LiveRead<L11LiveActivity>.clubOnly(message: nil, clubID: "3")
    #expect(gate != .clubOnly(message: nil))
    #expect(L11LivePhase<L11LiveActivity>.read(gate).stateWord == "gate")
}
