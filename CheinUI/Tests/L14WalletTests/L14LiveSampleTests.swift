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

    @Test func sheetStatesOpenTheirSheet() {
        let session = L14Screen.session(pageID: "withdraw-history", state: "sheet-withdrawal", lang: .zh, params: [:])
        #expect(session.sheet == .withdrawal)
        #expect(session.pickedWithdrawal() != nil)
        let points = L14Screen.session(pageID: "points-history", state: "sheet-point", lang: .zh, params: [:])
        #expect(points.sheet == .point)
        #expect(points.pickedPoint() != nil)
        for page in L14Wallet.pages {
            for state in page.states where state.hasPrefix("sheet-") {
                #expect(L14Screen.sheetStates[state] != nil, "\(page.id)@\(state)")
            }
        }
    }

    @Test func sampleStatesKeepTheSamples() {
        #expect(!L14Screen.session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:]).isLive)
    }
}

/// A live provider whose cancel and delete wait until the test lets them answer.
@MainActor
final class L14HeldWrites: L14WalletData {
    var l14SignedIn: Bool { true }
    var cancels: Int = 0
    var deletes: Int = 0
    var released: Bool = false

    private func hold() async {
        var rounds: Int = 0
        while !released && rounds < 5_000 {
            rounds += 1
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
    }

    func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview> { .failed(message: "") }
    func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice> { .failed(message: "") }
    func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite { .failed }
    func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite { .failed }
    func l14DeleteTitle(id: String) async -> L14WalletWrite {
        deletes += 1
        await hold()
        return .done
    }
    func l14CancelInvoice(id: String) async -> L14WalletWrite {
        cancels += 1
        await hold()
        return .done
    }
    func l14Points() async -> CheinLoad<[L14WalletPoint]> { .failed(message: "") }
    func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> { .failed(message: "") }
}

/// 撤回申请 and 删除抬头: a second confirm while the first request runs sends nothing; after its answer one may send again.
@MainActor
@Suite struct L14WriteInFlightTests {
    private func settle(_ until: () -> Bool) async {
        var rounds: Int = 0
        while !until() && rounds < 5_000 {
            rounds += 1
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
    }

    @Test func secondCancelConfirmWhileTheFirstRunsSendsNothing() async {
        let data = L14HeldWrites()
        let session = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "7"], data: data)
        session.withdrawInvoice("7")
        session.withdrawInvoice("7")
        await settle { data.cancels > 0 }
        #expect(data.cancels == 1)
        #expect(session.writesInFlight.contains("cancel:7"))
        data.released = true
        await settle { session.writesInFlight.isEmpty }
        #expect(session.writesInFlight.isEmpty)
        session.withdrawInvoice("7")
        await settle { data.cancels > 1 }
        #expect(data.cancels == 2)
    }

    @Test func secondDeleteConfirmWhileTheFirstRunsSendsNothing() async {
        let data = L14HeldWrites()
        let session = L14Session(pageID: "invoice-titles", state: "normal", lang: .zh, params: [:], data: data)
        session.deleteTitle("3")
        session.deleteTitle("3")
        await settle { data.deletes > 0 }
        #expect(data.deletes == 1)
        data.released = true
        await settle { session.writesInFlight.isEmpty }
        #expect(session.writesInFlight.isEmpty)
        #expect(data.deletes == 1)
    }
}
#endif
