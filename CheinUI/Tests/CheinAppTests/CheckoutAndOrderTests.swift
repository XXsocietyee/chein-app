import Testing
import CheinDesign
@testable import L11Checkout
@testable import L13Orders
@testable import L14Wallet

@MainActor @Test func checkoutRequiresParticipantsConsentAndExplicitNonrefundableApproval() {
    let store = L11Store()
    store.applyCheckout("no-participant")
    store.beginPay(lang: .zh)
    #expect(store.sheet == .participants)
    store.applyCheckout("unchecked")
    store.beginPay(lang: .zh)
    #expect(store.sheet == nil)
    #expect(store.toastText != nil)
    store.applyCheckout("nonrefundable")
    store.consent = true
    store.beginPay(lang: .zh)
    #expect(store.dialog?.id == "nonrefundable")
    #expect(store.sheet == nil)
    store.confirmNonrefundable()
    #expect(store.sheet == .pay)
    #expect(store.dialog == nil)
    #expect(!store.payBusy)
    #expect(store.path.isEmpty)
}

@MainActor @Test func cancelledCheckoutPreviewRejectsLateConfirmation() {
    let store = L11Store()
    store.applyCheckout("normal")
    store.consent = true
    store.beginPay(lang: .en)
    store.confirmPayment()
    defer { store.stopPaymentPreview() }
    #expect(store.payBusy)
    #expect(store.sheet == .result)
    store.beginPay(lang: .en)
    store.confirmPayment()
    #expect(store.sheet == .result)
    store.cancelPayment(lang: .en)
    store.confirmPayment()
    #expect(!store.payBusy)
    #expect(store.sheet == nil)
    #expect(store.path.isEmpty)
}

@MainActor @Test func rejectedCouponsCannotReplaceAnAppliedDiscount() {
    let store = L11Store()
    store.applyCheckout("normal")
    store.selectCoupon("c1", lang: .en)
    #expect(store.quote.total == 58)
    for invalid in ["c4", "c5", "missing-coupon"] {
        store.selectCoupon(invalid, lang: .en)
        #expect(store.couponID == "c1")
        #expect(store.quote.total == 58)
    }
    store.selectCoupon("", lang: .en)
    #expect(store.couponID == nil)
    #expect(store.quote.total == 68)
}

@MainActor @Test func refundUsesTicketOrderInsteadOfPreviouslyViewedOrder() throws {
    let session = L13Session()
    let ticket = try #require(session.tickets.first { !$0.locked && !$0.completed })
    let previous = try #require(session.orders.first { $0.id != ticket.orderID })
    session.adopt(page: "order-detail", params: ["id": previous.id])
    session.go("refund", params: ["id": ticket.orderID])
    let hop = try #require(session.path.last)
    #expect(hop.id == "refund")
    #expect(hop.params["id"] == ticket.orderID)
    session.adopt(page: hop.id, params: hop.params)
    #expect(session.orderID == ticket.orderID)
    #expect(session.order()?.id == ticket.orderID)
}

@MainActor @Test func undoingARefundedOrderDeletionCannotRestoreItsEntryCode() throws {
    let session = L13Session()
    let ticket = try #require(session.tickets.first { !$0.locked && !$0.completed })
    session.updateOrder(ticket.orderID) { $0.status = .refunded }
    let before = session.orders.map(\.id)
    session.deleteOrder(ticket.orderID)
    #expect(session.orders.count == before.count - 1)
    #expect(session.codeBlockReason(for: ticket.id) != nil)
    session.takeUndo()
    session.takeUndo()
    #expect(session.orders.map(\.id) == before)
    #expect(session.codeBlockReason(for: ticket.id) != nil)
}

@MainActor @Test func invoiceSelectionCannotMixIssuersOrResubmitAnUnknownResult() {
    let session = L14Session(pageID: "invoice-apply", state: "normal", lang: .zh)
    session.toggleOrder("o4", group: "g3", blocked: true)
    #expect(session.applyCount == 0)
    session.toggleOrder("o1", group: "g1", blocked: false)
    session.toggleOrder("o5", group: "g2", blocked: false)
    #expect(session.applyCount == 1)
    #expect(session.applyTotal == 126)
    #expect(session.issuerID == "g1")
    #expect(session.applyBlock() == nil)
    session.setState("unknown")
    session.setState("max")
    session.setState("failed")
    session.toggleOrder("o1", group: "g1", blocked: false)
    #expect(session.applyTotal == 126)
    let nonce = session.submitNonce
    session.beginApplySubmit()
    #expect(session.submitNonce == nonce)
    #expect(session.route.state == "unknown")
    session.resetApplySelection()
    #expect(session.applyCount == 0)
    #expect(session.issuerID == nil)
}

@MainActor @Test func personalInvoiceDraftIsScopedToTheCurrentTitleList() throws {
    let session = L14Session(pageID: "invoice-apply", state: "normal", lang: .zh)
    session.go("invoice-titles")
    session.go("invoice-title-edit")
    session.newTitleDraft?.name = "Test"
    session.newTitleDraft?.company = false
    session.newTitleDraft?.isDefault = true
    session.back(animation: nil)
    session.go("invoice-title-edit")
    let restored = try #require(session.newTitleDraft)
    #expect(restored.name == "Test")
    #expect(!restored.company)
    #expect(restored.isDefault)
    session.back(animation: nil)
    let existing = try #require(session.titles.first)
    session.go("invoice-title-edit", state: "edit", titleID: existing.id)
    #expect(session.newTitleDraft?.name == nil)
    session.back(animation: nil)
    session.go("invoice-title-edit")
    #expect(session.newTitleDraft?.name == "")
    session.newTitleDraft?.name = "Second"
    session.back(animation: nil)
    session.back(animation: nil)
    #expect(session.route.pageID == "invoice-apply")
    #expect(session.newTitleDraft?.name == nil)
    session.go("invoice-titles")
    session.go("invoice-title-edit")
    session.newTitleDraft?.name = "Third"
    session.setState("signed-out")
    #expect(session.newTitleDraft?.name == nil)
}



@MainActor @Test func transitionsDoNotExposeOldCodes() throws {
    let session = L13Session()
    let active = try #require(session.tickets.first { !$0.completed && !$0.locked && session.order(id: $0.orderID)?.status == .notStarted })
    let id = active.id
    #expect(session.codeBlockReason(for: id) == nil)
    for state: L13OrderStatus in [.completed, .pendingPayment, .cancelled, .refunding, .refunded] {
        session.updateOrder(active.orderID) { $0.status = state }
        let live = try #require(session.tickets.first { $0.id == id })
        #expect(live.locked || live.completed)
        #expect(session.codeBlockReason(for: id) != nil)
    }
    session.orders.removeAll { $0.id == active.orderID }
    #expect(session.codeBlockReason(for: id) != nil)
    #expect(session.codeBlockReason(for: "no-such-ticket") != nil)
}

@MainActor @Test func pendingCheckoutLetsTheUserChooseAnOrderWithoutStartingPayment() {
    let store = L11Store()
    store.applyCheckout("pending-order")
    CheckoutView(store: store).reviewPendingOrder()
    #expect(store.path == [L11Dest("order-list")])
    #expect(store.checkoutState == "pending-order")
    #expect(!store.payBusy)
    #expect(store.sheet == nil)
}

/// Release condition (ui-3, 12-24): 把姓名和手机号提供给主办方核验 starts unticked, on the first value and after every
/// reset into the page; paying without it keeps the reminder.
@MainActor @Test func checkoutConsentStartsUnticked() {
    let store = L11Store()
    #expect(store.consent == false)
    for state in ["normal", "free", "nonrefundable", "member-discount"] {
        store.consent = true
        store.applyCheckout(state)
        #expect(store.consent == false, "\(state)")
    }
    store.applyCheckout("normal")
    store.beginPay(lang: .zh)
    #expect(store.sheet == nil)
    #expect(store.toastText != nil)
}
