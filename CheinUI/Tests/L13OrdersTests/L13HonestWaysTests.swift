import CheinDesign
import CheinRoute
import Testing
@testable import L13Orders

/// 申请开票 on order-detail leads only where invoices are open: never a way into 发票功能暂未开放.
@MainActor private final class NoInvoiceAnswer: L13OrdersData {
    var access: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> { .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> { .empty }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .unknown }
    func refundOrder(id: String) async -> L13WriteResult { .unknown }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

@MainActor @Test func aProviderThatDoesNotSayInvoicesAreOpenOffersNoApply() {
    #expect(NoInvoiceAnswer().invoicesOpen == false)
    #expect(L13OrderDetailPage.liveApplyMode(status: .completed, invoicesOpen: false) == nil)
    #expect(L13OrderDetailPage.liveApplyMode(status: .notStarted, invoicesOpen: false) == nil)
}

@MainActor @Test func openInvoicesOfferApplyExceptWhileRefunding() {
    #expect(L13OrderDetailPage.liveApplyMode(status: .completed, invoicesOpen: true) == .can)
    #expect(L13OrderDetailPage.liveApplyMode(status: .notStarted, invoicesOpen: true) == .can)
    #expect(L13OrderDetailPage.liveApplyMode(status: .refunding, invoicesOpen: true) == nil)
}

/// 已调至最高亮度，离开后恢复: the screen is raised only while 提亮 is on and an entry code is shown.
@MainActor @Test func entryCodeRaisesBrightnessOnlyWhileACodeShows() {
    #expect(L13TicketDetailView.raisesBrightness(bright: true, live: "normal"))
    #expect(L13TicketDetailView.raisesBrightness(bright: true, live: "landscape"))
    #expect(!L13TicketDetailView.raisesBrightness(bright: false, live: "normal"))
    // Home Screen or app switcher with the code open: the player's brightness comes back.
    #expect(!L13TicketDetailView.raisesBrightness(bright: true, live: "normal", active: false))
    #expect(L13TicketDetailView.raisesBrightness(bright: true, live: "normal", active: true))
    for state in ["loading", "error", "used", "expired", "void", "signed-out"] {
        #expect(!L13TicketDetailView.raisesBrightness(bright: true, live: state))
    }
}

/// ticket-wallet · focus-missing keeps the approved texts (zzz-r2-1219f.js:355).
@Test func walletFocusMissingUsesTheApprovedTexts() {
    #expect(L13Copy.walletTicketNotFound.zh == "没找到这张票")
    #expect(L13Copy.walletTicketNotFound.en == "Ticket not found")
    #expect(L13Copy.walletTicketNotFoundDetail.zh == "回到参与记录再试一次")
    #expect(L13Copy.walletTicketNotFoundDetail.en == "Try again from your activity")
}

@MainActor private final class InvoicesOpen: L13OrdersData {
    var access: L13Access { .allowed }
    var invoicesOpen: Bool { true }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> { .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> { .failed(message: "x") }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .unknown }
    func refundOrder(id: String) async -> L13WriteResult { .unknown }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

/// 发票 in the order and wallet menus and the order-list bar: live only where the provider says invoices are open.
@MainActor @Test func invoiceWaysFollowTheProvider() {
    #expect(L13Session(data: NoInvoiceAnswer()).invoicesOpen == false)
    #expect(L13Session(data: InvoicesOpen()).invoicesOpen)
    #expect(L13Session(data: nil).invoicesOpen)
}

/// 刷新票夹 says 票夹已是最新 only after a read that came back.
@MainActor @Test func walletRefreshClaimsFreshOnlyAfterARead() async {
    #expect(L13Session.walletRefreshSucceeded("normal"))
    #expect(L13Session.walletRefreshSucceeded("empty"))
    #expect(!L13Session.walletRefreshSucceeded("error"))
    #expect(!L13Session.walletRefreshSucceeded("signed-out"))
    let session = L13Session(data: InvoicesOpen())
    #expect(await session.l13LoadTickets(InvoicesOpen()) == "error")
}

/// coupon-detail with codes off (ui-3, 12-24): live, no code well and no line that promises a way to redeem.
@Test func codesOffShowsOnlyTheCouponFactsLive() {
    #expect(L13CouponDetailView.showsNoCode(phase: .off, live: true))
    #expect(!L13CouponDetailView.showsNoCode(phase: .off, live: false))
    #expect(!L13CouponDetailView.showsNoCode(phase: .ready, live: true))
    #expect(!L13CouponDetailView.showsNoCode(phase: .serviceDisabled, live: true))
}

/// ticket-detail (ui-3, 12-24): no offline code in 1.0; live never shows 离线码 or the cached-content banner.
@MainActor @Test func liveNeverMentionsAnOfflineCode() {
    #expect(!L13TicketDetailView.showsOffline("offline", hasData: true))
    #expect(L13TicketDetailView.showsOffline("offline", hasData: false))
    #expect(!L13TicketDetailView.showsOffline("normal", hasData: false))
}

/// Failed pages name the page (review 12-24): 订单加载失败, 优惠券加载失败, 票夹没有打开, 门票加载失败; coupon-detail
/// keeps 加载失败. The second line is the R2 kit's 检查网络后重试 (batch 29).
@Test func walletAndCouponErrorsUseTheAppWording() {
    #expect(L13StateCopy.ordersError.zh == "订单加载失败")
    #expect(L13StateCopy.orderError.en == "Couldn’t load this order")
    #expect(L13StateCopy.couponsError.zh == "优惠券加载失败")
    #expect(L13StateCopy.walletError.zh == "票夹没有打开")
    #expect(L13StateCopy.walletError.en == "Couldn’t open ticket wallet")
    #expect(L13StateCopy.errorDetail.zh == "检查网络后重试")
    #expect(L13Copy.walletError.zh == "门票加载失败")
    #expect(L13Copy.couponError.zh == "加载失败")
    #expect(L13Copy.walletErrorDetail.zh == "网络异常，请稍后重试")
    #expect(L13Copy.couponNetwork.en == "Network error. Please try again later.")
}

/// order-detail writes days one way (ui-3, 12-24): 12月12日, as 可申请退款至 12月11日 19:30.
@Test func orderDetailUsesOneDayForm() {
    #expect(L13PageDate.text("12.12 19:30 – 21:30", lang: .zh) == "12月12日 19:30 – 21:30")
    #expect(L13PageDate.text("12.12 19:30 – 12.12 21:30", lang: .zh) == "12月12日 19:30 – 21:30")
    #expect(L13PageDate.text("12.09 09:00 – 01.09 23:59", lang: .zh) == "12月9日 09:00 – 1月9日 23:59")
    #expect(L13PageDate.text("12.12 19:30 – 21:30", lang: .en) == "Dec 12, 19:30 – 21:30")
    #expect(L13PageDate.text("12.12", lang: .en) == "Dec 12")
    #expect(L13PageDate.text("—", lang: .zh) == "—")
    #expect(L13PageDate.text("可玩至 1月3日", lang: .zh) == "可玩至 1月3日")
}

/// ticket-wallet@qr-error: 全屏 only while a code is on the card.
@MainActor @Test func fullScreenOnlyWithACode() {
    #expect(L13TicketWalletView.offersFullScreen(completed: false, qr: "ready"))
    for qr in ["idle", "loading", "error"] {
        #expect(!L13TicketWalletView.offersFullScreen(completed: false, qr: qr))
    }
    #expect(!L13TicketWalletView.offersFullScreen(completed: true, qr: "ready"))
}

/// order-detail timeline (ui-3, 12-24): every English step text comes from the English half, no Chinese character.
@Test func timelineStepsInEnglishHoldNoChinese() {
    func hasChinese(_ text: String) -> Bool { text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) } }
    for raw in ["12.12 19:30 – 21:30", "12.12 19:30 – 12.13 01:00", "12.09 09:00 – 01.09 23:59", "12.20", "—"] {
        let when = L13PageDate.copy(CheinCopy(zh: raw, en: raw))
        for step in [L13PageDate.stepStart(when), L13PageDate.stepEnd(when), L13PageDate.stepDay(when)] {
            #expect(!hasChinese(step.en), "\(raw): \(step.en)")
        }
    }
    let when = L13PageDate.copy(CheinCopy(zh: "12.12 19:30 – 21:30", en: "12.12 19:30 – 21:30"))
    #expect(L13PageDate.stepStart(when).en == "Dec 12, 19:30")
    #expect(L13PageDate.stepEnd(when).en == "Dec 12, 21:30")
    #expect(L13PageDate.stepEnd(when).zh == "12月12日 21:30")
    #expect(L13PageDate.stepDay(when).en == "Dec 12")
    #expect(L13PageDate.stepDay(when).zh == "12月12日")
    #expect(L13PageDate.stepEnd(L13PageDate.copy(CheinCopy(zh: "12.12 19:30 – 12.13 01:00", en: "12.12 19:30 – 12.13 01:00"))).en == "Dec 13, 01:00")
}

/// Tenth group, orders: a refund figure carries the order's own currency; none sent or CNY stays ¥.
@Test func refundFiguresKeepTheOrdersCurrency() {
    #expect(L13Money.compact(12, currency: nil) == "¥12")
    #expect(L13Money.compact(12, currency: "CNY") == "¥12")
    #expect(L13Money.exact(12.5, currency: "usd") == "US$12.50")
    #expect(L13Money.compact(8, currency: "USD") == "US$8")
    #expect(L13Money.exact(3, currency: "EUR") == "EUR 3.00")
    let quote: L13RefundQuote = L13RefundQuote(refundable: true, manualReview: false, amount: 10, percent: nil, reason: nil, currency: "USD")
    #expect(quote.currency == "USD")
    #expect(quote != L13RefundQuote(refundable: true, manualReview: false, amount: 10, percent: nil, reason: nil))
}
