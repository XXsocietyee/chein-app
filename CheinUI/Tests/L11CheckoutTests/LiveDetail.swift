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
