#if DEBUG
import CheinDesign
import CheinRoute
import Testing
@testable import L14Wallet

/// `<page>@live` pictures draw the live pages with scripted answers.
@MainActor
@Suite struct L14LiveSampleTests {
    @Test func everyPageListsItsLivePicture() {
        for page in L14Wallet.pages {
            #expect(page.states.contains("live"), "\(page.id)")
        }
        #expect(L14LiveSample.mode(for: "live") == .filled)
        #expect(L14LiveSample.mode(for: "normal") == nil)
    }

    @Test func liveInvoiceDetailReadsItsScriptedApplication() async {
        let session = L14Screen.session(pageID: "invoice-detail", state: "live", lang: .zh, params: [:])
        #expect(session.isLive)
        #expect(session.route.state == "loading")
        await session.liveLoad()
        #expect(session.route.state == "normal")
        #expect(session.detailInvoice()?.id == "8797")
    }

    @Test func liveWithdrawalsAndPointsLoad() async {
        let withdrawals = L14Screen.session(pageID: "withdraw-history", state: "live", lang: .zh, params: [:])
        await withdrawals.liveLoad()
        #expect(withdrawals.withdrawals().count == 4)
        let points = L14Screen.session(pageID: "points-history", state: "live", lang: .en, params: [:])
        await points.liveLoad()
        #expect(points.route.state == "normal")
    }

    @Test func sampleStatesKeepTheSamples() {
        #expect(!L14Screen.session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:]).isLive)
    }
}
#endif
