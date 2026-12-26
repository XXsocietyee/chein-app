import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L13Orders

// All-in tests (ui-3, 12-26) for the L13 pages and their live provider seam: load states, refusals with and
// without a reason, no answer, one request per tap, and what the session opens. A recording fake stands in for
// the app's `L13OrdersLive`; nothing here reaches a server.

@MainActor private final class AllIn13Data: L13OrdersData {
    var accessValue: L13Access = .allowed
    var access: L13Access { accessValue }

    var listAnswer: CheinLoad<[L13Order]> = .empty
    var orderAnswers: [String: CheinLoad<L13Order>] = [:]
    var ticketAnswer: CheinLoad<[L13Ticket]> = .empty
    var couponListAnswer: CheinLoad<[L13Coupon]> = .empty
    var couponAnswer: CheinLoad<L13Coupon> = .empty

    private(set) var listReads = 0
    private(set) var orderReads: [String] = []
    private(set) var ticketReads = 0
    private(set) var couponListReads = 0
    private(set) var couponReads: [String] = []
    private(set) var cancels: [String] = []
    private(set) var refunds: [String] = []

    func orders() async -> CheinLoad<[L13Order]> {
        listReads += 1
        return listAnswer
    }

    func order(id: String) async -> CheinLoad<L13Order> {
        orderReads.append(id)
        return orderAnswers[id] ?? .empty
    }

    func tickets() async -> CheinLoad<[L13Ticket]> {
        ticketReads += 1
        return ticketAnswer
    }

    func coupons() async -> CheinLoad<[L13Coupon]> {
        couponListReads += 1
        return couponListAnswer
    }

    func coupon(id: String) async -> CheinLoad<L13Coupon> {
        couponReads.append(id)
        return couponAnswer
    }

    func cancelOrder(id: String) async -> L13WriteResult {
        cancels.append(id)
        return .unknown
    }

    func refundOrder(id: String) async -> L13WriteResult {
        refunds.append(id)
        return .unknown
    }

    func entryCode(ticketID: String) async -> L13EntryCode { .unreachable }
}

private func allIn13Order(_ id: String, status: L13OrderStatus = .notStarted, qty: Int = 1) -> L13Order {
    L13Order(id: id, title: CheinCopy(zh: "城市定向 \(id)", en: "Orienteering \(id)"), mode: CheinCopy(zh: "自由探索", en: "Free Explore"),
             modeTone: .ok, when: CheinCopy(zh: "—", en: "—"), address: nil, status: status, price: 39, qty: qty, points: 0,
             pointYuan: 0, number: "R\(id)", ticket: CheinCopy(zh: "单人票", en: "Single ticket"), org: CheinCopy(zh: "", en: ""),
             team: false, free: false, reason: nil)
}

private func allIn13Ticket(_ id: String, locked: Bool = false, completed: Bool = false, tag: CheinCopy? = nil) -> L13Ticket {
    L13Ticket(id: id, title: CheinCopy(zh: "票 \(id)", en: "Ticket \(id)"), subtitle: CheinCopy(zh: "自由探索", en: "Free Explore"),
              tag: tag, expiry: nil, tone: .ok, team: nil, orderID: id, locked: locked, completed: completed, noGame: false, play: [:])
}

private func allIn13Coupon(_ id: String, status: L13CouponState = .ready, notStarted: Bool = false) -> L13Coupon {
    L13Coupon(id: id, name: CheinCopy(zh: "券 \(id)", en: "Coupon \(id)"), status: status, notStarted: notStarted,
              detail: CheinCopy(zh: "—", en: "—"), shop: nil, date: CheinCopy(zh: "—", en: "—"),
              merchant: CheinCopy(zh: "店", en: "Shop"), used: nil)
}

/// Waits (at most about 3 s) until the session shows a toast; the menu refresh answers in its own task.
@MainActor private func allIn13WaitForToast(_ session: L13Session) async {
    for _ in 0..<300 {
        if session.toastText != nil { return }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
}

// MARK: order-list load states

/// order-list@signed-out / @no-permission: a guest or a merchant account sends no order read at all.
@MainActor @Test func allIn13GuestAndMerchantSendNoOrderRead() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.accessValue = .signedOut
    #expect(await session.l13LoadOrders(data) == "signed-out")
    data.accessValue = .noPermission
    #expect(await session.l13LoadOrders(data) == "no-permission")
    #expect(data.listReads == 0)
    #expect(session.orders.isEmpty)
}

/// order-list@partial: a failed re-read over shown orders keeps them on screen (the page adds 订单刷新失败);
/// a read still running counts as failed, never as empty.
@MainActor @Test func allIn13FailedListReadKeepsTheShownOrders() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.listAnswer = .loaded([allIn13Order("8101"), allIn13Order("8102")])
    #expect(await session.l13LoadOrders(data) == "normal")
    data.listAnswer = .failed(message: "网络异常")
    #expect(await session.l13LoadOrders(data) == "error")
    #expect(session.orders.map(\.id) == ["8101", "8102"])
    data.listAnswer = .loading
    #expect(await session.l13LoadOrders(data) == "error")
    #expect(session.orders.map(\.id) == ["8101", "8102"])
    #expect(data.listReads == 3)
}

/// order-list@empty: an empty answer (either form) clears what was shown before.
@MainActor @Test func allIn13EmptyListAnswerClearsTheOrders() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.listAnswer = .loaded([allIn13Order("8101")])
    #expect(await session.l13LoadOrders(data) == "normal")
    data.listAnswer = .loaded([])
    #expect(await session.l13LoadOrders(data) == "empty")
    #expect(session.orders.isEmpty)
    data.listAnswer = .loaded([allIn13Order("8101")])
    _ = await session.l13LoadOrders(data)
    data.listAnswer = .empty
    #expect(await session.l13LoadOrders(data) == "empty")
    #expect(session.orders.isEmpty)
}

// MARK: order-detail reads

/// order-detail: a fresh read replaces its own row in place (the list keeps its order), a new id is put in
/// front, and a failed read leaves the shown row as it was.
@MainActor @Test func allIn13OrderReadReplacesItsRowInPlace() async throws {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.listAnswer = .loaded([allIn13Order("8101"), allIn13Order("8102")])
    _ = await session.l13LoadOrders(data)

    data.orderAnswers["8102"] = .loaded(allIn13Order("8102", status: .refunding))
    #expect(await session.l13LoadOrder(data, id: "8102") == "normal")
    #expect(session.orders.map(\.id) == ["8101", "8102"])
    #expect(try #require(session.order(id: "8102")).status == .refunding)

    data.orderAnswers["8103"] = .loaded(allIn13Order("8103"))
    #expect(await session.l13LoadOrder(data, id: "8103") == "normal")
    #expect(session.orders.map(\.id) == ["8103", "8101", "8102"])

    data.orderAnswers["8101"] = .failed(message: "网络异常")
    #expect(await session.l13LoadOrder(data, id: "8101") == "error")
    #expect(try #require(session.order(id: "8101")).status == .notStarted)
    #expect(data.orderReads == ["8102", "8103", "8101"])
}

// MARK: Writes (取消报名 / 取消并退款): the answer decides, one read at most

/// Done: the order is read again once so the page shows the server's state, then the success line.
@MainActor @Test func allIn13DoneWriteReadsTheOrderOnceThenSaysDone() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.orderAnswers["8101"] = .loaded(allIn13Order("8101", status: .cancelled))
    let ok = await session.l13Finish(.done, orderID: "8101", success: L13Copy.signupCancelled, data: data)
    #expect(ok)
    #expect(data.orderReads == ["8101"])
    #expect(session.order(id: "8101")?.status == .cancelled)
    #expect(session.toastText == L13Copy.signupCancelled.zh)
    #expect(session.haptic == .success)
    #expect(session.path.isEmpty)
    // The finish itself never sends a write: the page sent the one request before.
    #expect(data.refunds.isEmpty && data.cancels.isEmpty)
}

/// Refused with the server's reason: that sentence is the toast; no re-read, no success, nothing opened.
@MainActor @Test func allIn13RefusedWriteKeepsTheServerSentence() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    let reason = "活动开始前 24 小时内不可退款"
    let ok = await session.l13Finish(.refused(message: reason), orderID: "8101", success: L13Copy.signupCancelled, data: data)
    #expect(!ok)
    #expect(session.toastText == reason)
    #expect(session.haptic == .error)
    #expect(data.orderReads.isEmpty)
    #expect(session.path.isEmpty)
}

/// No answer: our own 提交结果未知 line, never the success line and never the refusal haptic; no re-read.
@MainActor @Test func allIn13UnknownWriteIsNeitherDoneNorFailed() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    let ok = await session.l13Finish(.unknown, orderID: "8101", success: L13Copy.signupCancelled, data: data)
    #expect(!ok)
    #expect(session.toastText == L13LiveCopy.writeUnknown.zh)
    #expect(session.toastText != L13Copy.signupCancelled.zh)
    #expect(session.haptic == .warning)
    #expect(data.orderReads.isEmpty)
}

/// Signed out during the write: the sign-in page opens, the order is not read.
@MainActor @Test func allIn13SignedOutWriteOpensLogin() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    let ok = await session.l13Finish(.needsSignIn, orderID: "8101", success: L13Copy.signupCancelled, data: data)
    #expect(!ok)
    #expect(session.path.last?.id == CheinLink.to("login"))
    #expect(session.toastText == L13Copy.signedOutTitle.zh)
    #expect(data.orderReads.isEmpty)
}

/// A confirm dialog (取消报名) runs its action once: a second confirm after it closed sends nothing.
@MainActor @Test func allIn13ConfirmRunsItsActionOnce() {
    let session = L13Session(data: AllIn13Data())
    var runs = 0
    session.ask(L13Dialog(title: L13Copy.cancelSignupTitle, message: L13Copy.cancelSignupMessage, confirm: L13Copy.cancelSignup,
                          cancel: L13Copy.notNow, destructive: true, onConfirm: { runs += 1 }))
    #expect(session.dialog != nil)
    session.confirmDialog()
    session.confirmDialog()
    #expect(runs == 1)
    #expect(session.dialog == nil)
}

// MARK: ticket-wallet

/// 刷新票夹 in the menu: one read per tap; a failed read says 刷新失败，请重试, never 票夹已是最新.
@MainActor @Test func allIn13MenuRefreshFailureIsNotFresh() async {
    let data = AllIn13Data()
    data.ticketAnswer = .failed(message: "网络异常")
    let session = L13Session(data: data)
    session.refreshWalletFromMenu()
    await allIn13WaitForToast(session)
    #expect(data.ticketReads == 1)
    #expect(session.toastText == L13Copy.refreshFailedRetry.zh)
    #expect(session.haptic == .error)
    #expect(session.liveTickets == nil)
}

/// 刷新票夹 that comes back: 票夹已是最新 and the read tickets on screen.
@MainActor @Test func allIn13MenuRefreshThatComesBackIsFresh() async {
    let data = AllIn13Data()
    data.ticketAnswer = .loaded([allIn13Ticket("7001")])
    let session = L13Session(data: data)
    session.refreshWalletFromMenu()
    await allIn13WaitForToast(session)
    #expect(data.ticketReads == 1)
    #expect(session.toastText == L13Copy.walletFresh.zh)
    #expect(session.haptic == .success)
    #expect(session.liveTickets?.map(\.id) == ["7001"])
}

/// ticket-detail: a live ticket shows its code only when usable; a locked one gives its own tag (退款中), a
/// cleared one says no code is needed. No code is asked for a blocked ticket.
@MainActor @Test func allIn13LiveTicketCodeBlockFollowsTheServerState() async {
    let data = AllIn13Data()
    let refunding = CheinCopy(zh: "退款中", en: "Refunding")
    data.ticketAnswer = .loaded([
        allIn13Ticket("7001"),
        allIn13Ticket("7002", locked: true, tag: refunding),
        allIn13Ticket("7003", completed: true)
    ])
    let session = L13Session(data: data)
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.codeBlockReason(for: "7001") == nil)
    #expect(session.codeBlockReason(for: "7002") == refunding)
    #expect(session.codeBlockReason(for: "7003") == L13Copy.clearedNoCode)
}

// MARK: coupon-wallet / coupon-detail

/// coupon-wallet: a failed read is the error state and never shows a sample coupon; a merchant account still
/// reads its coupons (only a guest sends nothing).
@MainActor @Test func allIn13CouponListStates() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.couponListAnswer = .failed(message: "网络异常")
    #expect(await session.l13LoadCoupons(data) == "error")
    #expect(session.coupons.isEmpty)
    data.couponListAnswer = .loaded([])
    #expect(await session.l13LoadCoupons(data) == "empty")
    data.accessValue = .noPermission
    data.couponListAnswer = .loaded([allIn13Coupon("5001")])
    #expect(await session.l13LoadCoupons(data) == "normal")
    #expect(session.coupons.map(\.id) == ["5001"])
    #expect(data.couponListReads == 3)
}

/// coupon-detail opens in the state the server's coupon has; someone else's coupon is not-mine, a failed read
/// is error. A second read of the same coupon updates it, never a second row.
@MainActor @Test func allIn13CouponDetailOpensInTheServerState() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.couponAnswer = .loaded(allIn13Coupon("5001"))
    #expect(await session.l13LoadCoupon(data, id: "5001") == "normal")
    data.couponAnswer = .loaded(allIn13Coupon("5001", status: .used))
    #expect(await session.l13LoadCoupon(data, id: "5001") == "used")
    #expect(session.coupons.map(\.id) == ["5001"])
    data.couponAnswer = .loaded(allIn13Coupon("5002", notStarted: true))
    #expect(await session.l13LoadCoupon(data, id: "5002") == "not-started")
    data.couponAnswer = .empty
    #expect(await session.l13LoadCoupon(data, id: "5003") == "not-mine")
    data.couponAnswer = .failed(message: "网络异常")
    #expect(await session.l13LoadCoupon(data, id: "5004") == "error")
    #expect(data.couponReads == ["5001", "5001", "5002", "5003", "5004"])
}

// MARK: What the buttons open

/// 申请退款 / 查看详情 / 查看订单 push their page with the order the player chose; a page adopts its own id, an
/// empty id changes nothing, and back pops one page.
@MainActor @Test func allIn13PagesCarryTheChosenOrder() {
    let session = L13Session(data: AllIn13Data())
    session.orderID = "8101"
    session.go("refund")
    session.go("order-detail")
    let ids: [String?] = session.path.map { $0.params["id"] }
    #expect(ids == ["8101", "8101"])
    session.adopt(page: CheinLink.to("coupon-detail"), params: ["id": "5001"])
    session.adopt(page: CheinLink.to("ticket-detail"), params: ["id": ""])
    #expect(session.couponID == "5001")
    #expect(session.ticketID.isEmpty)
    session.back()
    #expect(session.path.count == 1)
}

/// A sheet opened twice stacks once; the seat and coupon sheet titles come from the live item, never a sample.
@MainActor @Test func allIn13SheetsStackOnceAndTitleTheLiveItem() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    session.sheet = .customerService
    session.sheet = .customerService
    #expect(session.sheetStack.count == 1)
    session.sheet = nil
    #expect(session.sheetStack.isEmpty)

    #expect(L13SheetTitle.copy(for: .seats, session: session) == L13Copy.seats)
    #expect(L13SheetTitle.copy(for: .couponInfo, session: session) == L13Copy.coupons)
    data.orderAnswers["8101"] = .loaded(allIn13Order("8101", qty: 3))
    _ = await session.l13LoadOrder(data, id: "8101")
    session.orderID = "8101"
    #expect(L13SheetTitle.copy(for: .seats, session: session) == L13Copy.seatTitle(3))
}

/// order-list delete with 撤销: the row comes back at its own place.
@MainActor @Test func allIn13UndoPutsTheOrderBackInPlace() async {
    let data = AllIn13Data()
    let session = L13Session(data: data)
    data.listAnswer = .loaded([allIn13Order("8101"), allIn13Order("8102"), allIn13Order("8103")])
    _ = await session.l13LoadOrders(data)
    session.deleteOrder("8102")
    #expect(session.orders.map(\.id) == ["8101", "8103"])
    #expect(session.undo != nil)
    session.takeUndo()
    #expect(session.orders.map(\.id) == ["8101", "8102", "8103"])
    #expect(session.undo == nil)
}

@Test func anUnknownOrderStatusHasItsOwnWords() {
    #expect(L13OrderStatus.unknown.text.zh == "状态待确认")
    #expect(L13OrderStatus.unknown.text.zh != L13OrderStatus.inProgress.text.zh)
}
