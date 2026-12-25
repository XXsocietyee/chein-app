import Foundation
import Testing
import CheinRoute
@testable import L05Journey

enum L05JourneyContract {
    static let ids = [
        "journey-report",
        "journey-landing",
        "journey-seats",
        "journey-promo",
        "journey-settle",
        "journey-xmas",
        "journey-xmas-city",
        "p3-badge-wall",
        "p3-badge-3d",
        "p3-stamp-album",
        "p3-stamp-camera",
        "p3-object-cards",
        "game-recap",
        "quest-cert",
        "crew-diary"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L05Journey.pages.map(\.id) == L05JourneyContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L05Journey.pages.count == L05JourneyContract.ids.count)
    for page in L05Journey.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@MainActor @Test func l05Host() {
    CheinData.reset()
    for id in ["journey-landing", "journey-report", "journey-seats", "journey-settle", "p3-badge-3d"] {
        #expect(L05Entry.resolve(id, hosted: true) == .missing("missing-param"))
    }
    #expect(L05Entry.resolve("journey-xmas", hosted: true) == .session("journey-xmas"))
    #expect(L05Entry.resolve("journey-xmas-city", hosted: true) == .missing("notfound"))
    // order-list goes through the central router (CheinRoutedPage), not a lane bridge.
    #expect(L05Entry.resolve("order-list", hosted: true) == .local)
    #expect(L05Entry.resolve("p3-badge-wall", hosted: true) == .session("p3-badge-wall"))
    for id in L05JourneyContract.ids {
        #expect(L05Entry.resolve(id, hosted: false) == .local)
    }
}

@MainActor private final class L05StubData: L05JourneyData {
    var l05IsSignedIn: Bool { true }
    var l05StampCameraEnabled: Bool { false }
    func l05Promo() async -> CheinLoad<L05JourneyPromoLive> { .empty }
    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> { .empty }
    func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive> { .empty }
    func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive> { .empty }
    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> { .empty }
    func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult { .dropped }
    func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult { .unavailable }
}

/// With live data the bridged pages stay native; the 3D badge still needs a loaded live wall.
@MainActor @Test func l05HostLive() {
    CheinData.reset()
    L05JourneyLiveCache.badges = []
    CheinData.register(L05JourneyData.self, L05StubData())
    for id in ["journey-xmas", "journey-xmas-city", "p3-badge-wall", "journey-promo", "p3-stamp-album", "p3-stamp-camera", "p3-object-cards"] {
        #expect(L05Entry.resolve(id, hosted: true) == .local)
    }
    #expect(L05Entry.resolve("p3-badge-3d", hosted: true) == .missing("missing-param"))
    #expect(L05Entry.resolve("order-list", hosted: true) == .local)
    CheinData.reset()
}

#if DEBUG
/// `<page>@live`: only the state `live` on a page with its own live view installs the scripted providers.
@MainActor @Test func livePictureStateInstallsScriptedProviders() {
    CheinData.reset()
    #expect(L05LiveSample.start(pageID: "p3-badge-wall", state: "normal") == "normal")
    #expect(CheinData.resolve(L05JourneyData.self) == nil)
    // batch 28: journey-settle keeps its state name (the page opens on that step) and installs only its own provider.
    #expect(L05LiveSample.start(pageID: "journey-settle", state: "live") == "live")
    #expect(CheinData.resolve(L05JourneySettleData.self) != nil)
    #expect(CheinData.resolve(L05JourneyData.self) == nil)
    #expect(L05LiveSample.start(pageID: "journey-settle", state: "rank") == "rank")
    #expect(L05LiveSample.start(pageID: "p3-badge-wall", state: "live") == "normal")
    #expect(CheinData.resolve(L05JourneyData.self) != nil)
    #expect(CheinData.resolve(JourneyReportData.self) != nil)
    CheinData.reset()
}
#endif
