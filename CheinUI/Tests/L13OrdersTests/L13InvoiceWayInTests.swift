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
