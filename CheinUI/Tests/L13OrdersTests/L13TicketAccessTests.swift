#if DEBUG
import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L13Orders

/// QA-290: a provider whose 票夹 is readable for a guest (the Debug fixture wallet) while orders, coupons and writes
/// stay signed out. Counts every read so the test can prove no order or coupon request was made.
@MainActor private final class GuestTicketsOnly: L13OrdersData {
    var orderReads = 0
    var couponReads = 0
    var access: L13Access { .signedOut }
    var ticketAccess: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { orderReads += 1; return .empty }
    func order(id: String) async -> CheinLoad<L13Order> { orderReads += 1; return .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> {
        .loaded(L13FixtureTickets.tickets(records: [["id": "k1", "title": "外滩夜行", "status": "待使用"]]))
    }
    func coupons() async -> CheinLoad<[L13Coupon]> { couponReads += 1; return .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { couponReads += 1; return .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func refundOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

/// Any other provider: 票夹 follows `access` (the protocol default).
@MainActor private final class SignedOut: L13OrdersData {
    var ticketReads = 0
    var access: L13Access { .signedOut }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> { .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> { ticketReads += 1; return .empty }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func refundOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

@MainActor @Test func guestFixtureWalletLoadsTicketsButOrdersAndCouponsStaySignedOut() async {
    let data = GuestTicketsOnly()
    let session = L13Session()
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.liveTickets?.map(\.id) == ["k1"])
    #expect(await session.l13LoadOrders(data) == "signed-out")
    #expect(await session.l13LoadOrder(data, id: "o1") == "signed-out")
    #expect(await session.l13LoadCoupons(data) == "signed-out")
    #expect(await session.l13LoadCoupon(data, id: "c1") == "error")
    #expect(data.orderReads == 0)
    #expect(data.couponReads == 0)
}

@MainActor @Test func ticketAccessDefaultsToAccessForEveryOtherProvider() async {
    let data = SignedOut()
    #expect(data.ticketAccess == .signedOut)
    #expect(await L13Session().l13LoadTickets(data) == "signed-out")
    #expect(data.ticketReads == 0)
}

/// QA-379: a ticket without a code leads to the wallet, and back to it when the wallet is the page below.
@MainActor @Test func aTicketWithoutACodeLeadsToTheWallet() {
    let link = L13Session()
    link.rootPage = "ticket-detail"
    link.goTickets(focus: "t2")
    #expect(link.path.map(\.id) == ["ticket-wallet"])
    #expect(link.path.last?.params["focusId"] == "t2")

    let wallet = L13Session()
    wallet.rootPage = "ticket-wallet"
    wallet.go("ticket-detail", params: ["id": "gone"])
    wallet.goTickets()
    #expect(wallet.path.isEmpty)

    let order = L13Session()
    order.rootPage = "order-list"
    order.go("order-detail", params: ["id": "o1"])
    order.go("ticket-detail", params: ["id": "gone"])
    order.goTickets()
    #expect(order.path.map(\.id) == ["order-detail", "ticket-detail", "ticket-wallet"])
    #expect(order.codeBlockReason(for: "gone") == L13Copy.focusMissing)
}

// MARK: QA-573 · the kept 票夹 list

/// A wallet whose own read answers with `own` (the app's `walletOwn`); seats none.
@MainActor private final class KeptWalletData: L13OrdersData {
    var own: L13WalletOwn
    init(own: L13WalletOwn) { self.own = own }
    var access: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> { .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> { .empty }
    func walletOwn() async -> L13WalletOwn { own }
    /// 我的队伍 answers only when the test lets it.
    var teams: [String: L13TeamRef] = [:]
    var teamGate: Task<Void, Never>?
    func walletTeams() async -> [String: L13TeamRef] {
        await teamGate?.value
        return teams
    }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func refundOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func entryCode(ticketID: String) async -> L13EntryCode { .unreachable }
}

private func keptTicket(_ id: String, title: String = "外滩夜行") -> L13Ticket {
    L13Ticket(id: id, title: CheinCopy(zh: title, en: title), subtitle: CheinCopy(zh: "城市定向 · 外滩", en: "City Orienteering · 外滩"),
              tag: nil, expiry: CheinCopy(zh: "03.26 10:48 前有效", en: "Valid until Mar 26, 10:48"), tone: .warn,
              team: nil, orderID: id, locked: false, completed: false, noGame: false,
              play: ["topicId": "31", "registrationId": id], eventID: nil, topicID: "31")
}

private func keptStore() -> (L13KeptWalletStore, URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("kept-wallet-" + UUID().uuidString, isDirectory: true)
    return (L13KeptWalletStore(directory: folder), folder)
}

@Test func keptWalletBelongsToItsAccountAndServerOnly() {
    let (store, folder) = keptStore()
    defer { try? FileManager.default.removeItem(at: folder) }
    store.save([keptTicket("41")], accountID: 7, market: "cn")
    #expect(store.load(accountID: 7, market: "cn")?.map(\.id) == ["41"])
    #expect(store.load(accountID: 8, market: "cn") == nil)
    #expect(store.load(accountID: 7, market: "global") == nil)
    // A guest has no account: nothing is written or read.
    store.save([keptTicket("42")], accountID: 0, market: "cn")
    #expect(store.load(accountID: 0, market: "cn") == nil)
    // Bytes of another account under this account's name are refused.
    let other = L13KeptWallet.encode([keptTicket("43")], accountID: 8, market: "cn")
    #expect(other.flatMap { L13KeptWallet.decode($0, accountID: 7, market: "cn") } == nil)
}

@Test func keptWalletGoesAtSignOut() {
    let (store, folder) = keptStore()
    defer { try? FileManager.default.removeItem(at: folder) }
    store.save([keptTicket("41")], accountID: 7, market: "cn")
    store.save([keptTicket("51")], accountID: 9, market: "cn")
    store.removeAll()
    #expect(store.load(accountID: 7, market: "cn") == nil)
    #expect(store.load(accountID: 9, market: "cn") == nil)
    #expect(!FileManager.default.fileExists(atPath: folder.path))
}

@Test func anEmptyAnswerReplacesTheKeptList() {
    let (store, folder) = keptStore()
    defer { try? FileManager.default.removeItem(at: folder) }
    store.save([keptTicket("41")], accountID: 7, market: "cn")
    store.save([], accountID: 7, market: "cn")
    #expect(store.load(accountID: 7, market: "cn")?.isEmpty == true)
}

@Test func keptWalletStoresNoCodeTokenPlayOrSeat() throws {
    let seat = L13Ticket(id: "seat-9005", title: CheinCopy(zh: "城市相机漫步", en: "城市相机漫步"), subtitle: CheinCopy(zh: "同伴席位", en: "Companion seat"),
                         tag: nil, expiry: nil, tone: .ok, team: nil, orderID: "", locked: false, completed: false,
                         noGame: false, seat: true)
    let bytes = try #require(L13KeptWallet.encode([keptTicket("41"), seat], accountID: 7, market: "cn"))
    let text = String(decoding: bytes, as: UTF8.self)
    for word in ["code", "token", "qr", "phone", "registrationId", "play", "seat-9005"] {
        #expect(!text.lowercased().contains(word.lowercased()), "kept file holds \(word)")
    }
    let back = try #require(L13KeptWallet.decode(bytes, accountID: 7, market: "cn"))
    #expect(back.map(\.id) == ["41"])
    #expect(back.first?.play.isEmpty == true)
    #expect(back.first?.team == nil)
    #expect(back.first?.title.zh == "外滩夜行")
    #expect(back.first?.expiry?.en == "Valid until Mar 26, 10:48")
}

@Test func onlyAMissingConnectionCountsAsOffline() {
    #expect(L13KeptWallet.isConnectionLoss(URLError(.notConnectedToInternet)))
    #expect(L13KeptWallet.isConnectionLoss(URLError(.timedOut)))
    #expect(!L13KeptWallet.isConnectionLoss(URLError(.cancelled)))
    struct Refused: Error {}
    #expect(!L13KeptWallet.isConnectionLoss(Refused()))
}

@MainActor @Test func offlineShowsTheKeptListReadOnly() async {
    let data = KeptWalletData(own: L13WalletOwn(usable: [], upcoming: [], failure: "x", kept: [keptTicket("41")]))
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "offline")
    #expect(session.liveTickets?.map(\.id) == ["41"])
    // A kept ticket from the store opens no play.
    let (store, folder) = keptStore()
    defer { try? FileManager.default.removeItem(at: folder) }
    store.save([keptTicket("41")], accountID: 7, market: "cn")
    let read = store.load(accountID: 7, market: "cn") ?? []
    #expect(read.allSatisfy { !session.opensRecord($0) })
}

@MainActor @Test func aServerRefusalNeverShowsTheKeptList() async {
    // The app passes `kept` only for a missing connection; a refusal comes without it.
    let refused = KeptWalletData(own: L13WalletOwn(usable: [], upcoming: [], failure: "登录已失效"))
    let session = L13Session(data: refused)
    #expect(await session.l13LoadTickets(refused) == "error")
    #expect(session.liveTickets == nil)
    // A read that came back never carries a kept list.
    #expect(L13WalletOwn(usable: [], upcoming: [], failure: nil, kept: [keptTicket("41")]).kept == nil)
    // An empty kept list has nothing for the gate: the error block with 重试.
    let empty = KeptWalletData(own: L13WalletOwn(usable: [], upcoming: [], failure: "x", kept: []))
    #expect(await L13Session(data: empty).l13LoadTickets(empty) == "error")
}

@MainActor @Test func aSuccessfulReadReplacesTheKeptDeck() async {
    let data = KeptWalletData(own: L13WalletOwn(usable: [], upcoming: [], failure: "x", kept: [keptTicket("41")]))
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "offline")
    data.own = L13WalletOwn(usable: [], upcoming: [])
    #expect(await session.l13LoadTickets(data) == "empty")
    #expect(session.liveTickets?.isEmpty == true)
}
#endif

/// Review of #1598: the tickets show before 我的队伍 answers, and a newer read drops the older team answer.
@MainActor @Test func theTeamRowComesAfterTheTickets() async {
    let data = KeptWalletData(own: L13WalletOwn(usable: [keptTicket("41")], upcoming: []))
    data.teams = ["41": L13TeamRef(title: CheinCopy(zh: "夜行队", en: "夜行队"), count: "2/4", teamID: "9")]
    let (gate, open) = AsyncStream<Void>.makeStream()
    data.teamGate = Task { for await _ in gate { return } }
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.liveTickets?.map(\.id) == ["41"])
    #expect(session.liveTeams.isEmpty)
    let first = session.teamJoin
    open.yield()
    await first?.value
    #expect(session.liveTeams["41"]?.teamID == "9")
}
