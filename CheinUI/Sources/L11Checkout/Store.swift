import CheinRoute
import Observation
import SwiftUI
import CheinDesign

struct L11Dest: Hashable, Identifiable {
    var id: String
    var state: String
    var params: [String: String]

    init(_ id: String, state: String = "normal", params: [String: String] = [:]) {
        self.id = CheinLink.to(id)
        self.state = state
        self.params = params
    }
}

enum L11Sheet: Identifiable, Equatable, Hashable {
    case share
    case review
    case participants
    case tickets
    case coupons
    case pay
    case result
    case participantForm

    var id: String {
        switch self {
        case .share: "share"
        case .review: "review"
        case .participants: "participants"
        case .tickets: "tickets"
        case .coupons: "coupons"
        case .pay: "pay"
        case .result: "result"
        case .participantForm: "participantForm"
        }
    }
}

enum L11Dialog: Identifiable {
    case ticketFull
    case ownerConfirm
    case ownerDone
    case nonrefundable
    case pendingPay
    case leaveWaitlist
    case giveUpSpot
    case deleteParticipant
    case reward(Int)
    case address(full: Bool)
    case more

    var id: String {
        switch self {
        case .ticketFull: "ticketFull"
        case .ownerConfirm: "ownerConfirm"
        case .ownerDone: "ownerDone"
        case .nonrefundable: "nonrefundable"
        case .pendingPay: "pendingPay"
        case .leaveWaitlist: "leaveWaitlist"
        case .giveUpSpot: "giveUpSpot"
        case .deleteParticipant: "deleteParticipant"
        case .reward(let index): "reward-\(index)"
        case .address(let full): full ? "address-full" : "address-short"
        case .more: "more"
        }
    }
}

enum L11PayPhase: Equatable {
    case loading, ok, fail
}

@Observable
final class L11Store {
    var orderDestination: L11Dest?
    var path: [L11Dest] = [] {
        didSet { if path != oldValue { stopPaymentPreview() } }
    }
    var sheet: L11Sheet? {
        didSet { if oldValue == .result && sheet != .result { stopPaymentPreview() } }
    }
    var dialog: L11Dialog?
    var toastText: String?
    var haptic: CheinHaptic = .selection
    var hapticTick = 0

    var rootPage = "activity-detail"
    var rootState = "normal"

    var activityState = "normal"
    var officialState = "normal"
    /// The signed-up user's check-in for the official event: window, meeting time and the record once checked in.
    /// The page derives 18:30 开放 / 可签到 / 已签到 / 已截止 from it and the clock (`checkInNow`).
    var checkIn: L11CheckIn?
    /// The review host's clock offset, so a seeded state lands in its phase of the fixed fixture window.
    var clockShift: TimeInterval = 0
    /// 我的签到码 sheet (system sheet, full brightness while open).
    var showsCheckInCode = false
    /// A seeded checkin-code state opens the sheet once the page is on screen (a sheet presented before the page is
    /// in the window leaves a blank screen).
    var opensCheckInCodeOnAppear = false
    /// 拨打「城瘾官方」的电话？ — the contact-the-host confirmation.
    var callingHost = false
    /// The host was contacted once: the 活动流程 strip moves on to 联系主办.
    var contactedHost = false
    /// Bumped by 更换签到码 and every 30 s auto-refresh; part of the QR payload.
    var checkInSeed = 0
    var participantState = "normal"
    var successState = "normal"
    var checkoutState = "normal"

    var aid = "a1"
    var tid = "std"
    var qty = 1
    var picked: [String] = ["p1"]
    var participants: [L11Participant] = L11Fixtures.participants
    var couponID: String?
    var promo = ""
    var promoDraft = ""
    var promoError = ""
    var promoBusy = false
    var usePoints = false
    /// 把姓名和手机号提供给主办方核验: off on every way into the page; paying without it keeps the reminder.
    var consent = false
    var payMethod = "apple"
    var triedParticipants = false
    var waitlist: L11Wait = .none
    var nonrefConfirmed = false
    private var paymentTask: Task<Void, Error>?
    var payBusy: Bool { paymentTask != nil }
    var payPhase: L11PayPhase = .loading
    var offerSeconds = 15 * 60
    var pendingTicket = ""

    var selectedTicket = "std"
    var openTicket: String?
    var ticketAttention = false
    var ticketScroll = 0
    var ownerForm = false
    var ownerBusy = false
    var cancelReason = ""
    var extraComments: [L11Comment] = []
    var reviewRating = 0
    var reviewText = ""
    var reviewImages = 0
    var reviewBusy = false

    var editingID: String?
    var formName = ""
    var formPhone = ""
    var openFormOnAppear = false
    var successTotal: Double = 68
    var successQty = 1
    var successAid = "a1"
    var successTid = "std"

    var activity: L11Activity { L11Fixtures.activity(aid) }

    var ticket: L11Ticket {
        activity.tickets.first { $0.id == tid } ?? activity.tickets[0]
    }

    var need: Int { qty * max(ticket.seats, 1) }

    var maxQty: Int {
        let stock = ticket.left > 0 ? ticket.left : 1
        return max(1, min(L11Fixtures.maxPerOrder, stock))
    }

    var quote: L11Quote {
        let current = ticket
        let subtotal = current.price * Double(qty)
        let coupon = couponValue(subtotal)
        let promoOff = promo.isEmpty ? 0 : min(L11Fixtures.promoDiscount, max(0, subtotal - coupon))
        let after = max(0, subtotal - coupon - promoOff)
        let pointsMoney = usePoints ? min(Double(L11Fixtures.points) / 100, after) : 0
        let total = max(0, ((after - pointsMoney) * 100).rounded() / 100)
        return L11Quote(
            ticket: current,
            subtotal: subtotal,
            coupon: coupon,
            promo: promoOff,
            pointsMoney: pointsMoney,
            pointsUsed: Int((pointsMoney * 100).rounded()),
            total: total
        )
    }

    func bootstrap(pageID: String, state: String, params: [String: String] = [:]) {
        rootPage = pageID
        rootState = state
        switch pageID {
        case "activity-detail":
            applyActivity(state, id: params["id"] ?? "a1")
        case "official-detail":
            officialState = state
            seedCheckIn(state)
        case "checkout":
            // A topic SKU or session isn't an activity ticket. Never quote the default activity for it.
            guard params["topic"] == nil else { applyCheckout("missing-param"); return }
            applyCheckout(state)
            if state != "free" && state != "sold-out" && state != "waitlist" && state != "offered" && state != "closed" {
                if let a = params["aid"] {
                    guard L11Fixtures.activity(a).id == a else { applyCheckout("missing-param"); return }
                    aid = a
                }
                if let t = params["tid"] {
                    guard activity.tickets.contains(where: { $0.id == t }) else { applyCheckout("missing-param"); return }
                    tid = t
                } else if !activity.tickets.contains(where: { $0.id == tid }) {
                    tid = ticket.id
                }
                if let raw = params["qty"] {
                    guard let q = Int(raw), (1...maxQty).contains(q) else { applyCheckout("missing-param"); return }
                    qty = q
                }
            }
        case "checkout-success":
            applySuccess(state)
            if let a = params["aid"] { successAid = a; aid = a }
            if let t = params["tid"] { successTid = t; tid = t }
            if let q = params["qty"].flatMap({ Int($0) }) { successQty = max(1, q) }
            if let total = params["total"].flatMap({ Double($0) }) { successTotal = total }
        case "participant-pick":
            applyParticipants(state)
            openFormOnAppear = params["add"] != nil
        default:
            break
        }
    }

    func applyActivity(_ state: String, id: String? = nil) {
        activityState = state
        if let id {
            guard L11Fixtures.activity(id).id == id else { activityState = "missing-param"; return }
            aid = id
        }
        ownerForm = false
        ownerBusy = false
        cancelReason = ""
        extraComments = []
        reviewRating = 0
        reviewText = ""
        reviewImages = 0
        openTicket = nil
        ticketAttention = false
        ticketScroll = 0
        let first = activity.tickets.first { $0.left > 0 && !$0.passed }
        selectedTicket = first?.id ?? ""
    }

    func applyCheckout(_ state: String) {
        checkoutState = state
        aid = "a1"
        tid = "std"
        qty = 1
        picked = ["p1"]
        couponID = nil
        promo = ""
        promoDraft = ""
        promoError = ""
        promoBusy = false
        usePoints = false
        consent = false
        payMethod = "apple"
        triedParticipants = false
        waitlist = .none
        nonrefConfirmed = false
        stopPaymentPreview()
        payPhase = .loading
        offerSeconds = 15 * 60
        sheet = nil
        dialog = nil
        switch state {
        case "unchecked":
            consent = false
        case "no-participant":
            picked = []
            triedParticipants = true
        case "free":
            aid = "a2"
            tid = "free"
        case "sold-out", "waitlist", "offered":
            tid = "stu"
        case "closed":
            tid = "early"
        case "submit-failed", "failed":
            qty = 1
        default:
            break
        }
        if state == "waitlist" { waitlist = .waiting }
        if state == "offered" { waitlist = .offered }
        if state == "paying" {
            payPhase = .loading
            sheet = .result
        }
        if state == "failed" {
            payPhase = .fail
            sheet = .result
        }
        if state == "pending" {
            dialog = .pendingPay
        }
    }

    func applyParticipants(_ state: String) {
        participantState = state
        if state == "max" {
            qty = max(qty, 2)
            picked = Array(participants.prefix(need)).map(\.id)
        }
    }

    func applySuccess(_ state: String) {
        successState = state
        if state == "free" {
            successAid = "a2"
            successTid = "free"
            successQty = 1
            successTotal = 0
            aid = "a2"
            tid = "free"
        } else {
            successAid = "a1"
            successTid = "std"
            successQty = max(qty, 1)
            successTotal = 68
        }
    }

    func pulse(_ kind: CheinHaptic) {
        haptic = kind
        hapticTick += 1
    }

    func toast(_ text: String, haptic kind: CheinHaptic = .light) {
        toastText = text
        pulse(kind)
    }

    func go(_ id: String, state: String = "normal", params: [String: String] = [:]) {
        let destination = L11Dest(id, state: state, params: params)
        // Orders owns a separate NavigationStack. Keep checkout's local path intact.
        if (id == "ticket-wallet" || id == "order-list"), CheinRoute.canOpen(id) {
            stopPaymentPreview()
            orderDestination = destination
        } else {
            path.append(destination)
        }
        pulse(.medium)
    }

    func pop() {
        if path.isEmpty == false {
            path.removeLast()
        } else {
            CheinRoute.exitRoute()
        }
        pulse(.selection)
    }

    func openShare() {
        dialog = nil
        sheet = .share
        pulse(.light)
    }

    private func couponValue(_ subtotal: Double) -> Double {
        guard let id = couponID, let coupon = L11Fixtures.coupons.first(where: { $0.id == id }) else { return 0 }
        guard couponUsable(coupon, subtotal: subtotal) else { return 0 }
        if let rate = coupon.rate {
            return ((subtotal * (1 - rate)) * 100).rounded() / 100
        }
        return min(coupon.off, subtotal)
    }

    func couponUsable(_ coupon: L11Coupon, subtotal: Double) -> Bool {
        if coupon.expired { return false }
        if subtotal < coupon.minSpend { return false }
        if coupon.nightOnly && aid != "a1" { return false }
        return true
    }

    func trimPicked() {
        if picked.count > need {
            picked = Array(picked.prefix(need))
        }
    }

    func changeQty(by delta: Int, lang: CheinLang) {
        if delta < 0 && qty <= 1 {
            toast(L11TextPair.text(lang, zh: "至少 1 张", en: "At least 1"), haptic: .warning)
            return
        }
        if delta > 0 && qty >= maxQty {
            let message = ticket.left > 0 && ticket.left < L11Fixtures.maxPerOrder
                ? L11TextPair.text(lang, zh: "仅剩 \(ticket.left) 张", en: "Only \(ticket.left) left")
                : L11TextPair.text(lang, zh: "每单最多 \(L11Fixtures.maxPerOrder) 张", en: "Up to \(L11Fixtures.maxPerOrder) tickets per order")
            toast(message, haptic: .warning)
            return
        }
        qty += delta
        trimPicked()
        if let id = couponID, let coupon = L11Fixtures.coupons.first(where: { $0.id == id }), couponUsable(coupon, subtotal: quote.subtotal) == false {
            couponID = nil
            toast(L11TextPair.text(lang, zh: "优惠券不再满足门槛，已取消使用", en: "The coupon no longer meets the threshold and its use was canceled"), haptic: .warning)
        }
        pulse(.selection)
    }

    func toggleParticipant(_ id: String, lang: CheinLang) {
        if picked.contains(id) {
            picked.removeAll { $0 == id }
        } else if need == 1 {
            picked = [id]
        } else if picked.count >= need {
            toast(L11TextPair.text(lang, zh: "本单最多选择 \(need) 位参与人", en: "You can choose up to \(need) participants for this order"), haptic: .warning)
            return
        } else {
            picked.append(id)
        }
        pulse(.selection)
    }

    func finishParticipantSheet(lang: CheinLang) {
        sheet = nil
        if picked.count < need {
            triedParticipants = true
            toast(shortfallLine(need - picked.count, lang: lang), haptic: .warning)
        }
    }

    func selectCheckoutTicket(_ id: String, lang: CheinLang) {
        guard let next = activity.tickets.first(where: { $0.id == id }) else { return }
        if next.passed {
            toast(L11TextPair.text(lang, zh: "该场次已过", en: "This session has passed"), haptic: .warning)
            return
        }
        if next.left <= 0 {
            toast(L11TextPair.text(lang, zh: "该票种已售罄", en: "This ticket type is sold out"), haptic: .warning)
            return
        }
        tid = id
        if qty > maxQty { qty = maxQty }
        trimPicked()
        sheet = nil
        toast(L11TextPair.text(lang, zh: "已切换为\(next.name.text(lang))", en: "Switched to \(next.name.text(lang))"))
    }

    func selectCoupon(_ id: String, lang: CheinLang) {
        if id.isEmpty {
            couponID = nil
            sheet = nil
            pulse(.selection)
            return
        }
        guard let coupon = L11Fixtures.coupons.first(where: { $0.id == id }) else { return }
        if couponUsable(coupon, subtotal: quote.subtotal) == false {
            let message = coupon.expired
                ? L11TextPair.text(lang, zh: "优惠券已过期", en: "Coupon expired")
                : L11TextPair.text(lang, zh: "暂不满足使用条件", en: "Doesn't meet usage requirements yet")
            toast(message, haptic: .warning)
            return
        }
        couponID = id
        sheet = nil
        toast(L11TextPair.text(lang, zh: "已使用「\(coupon.name.text(lang))」", en: "Used “\(coupon.name.text(lang))”"))
    }

    func applyPromo(lang: CheinLang) {
        let code = promoDraft.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard code.isEmpty == false else {
            toast(L11TextPair.text(lang, zh: "请输入优惠码", en: "Enter a promo code"), haptic: .warning)
            return
        }
        promoBusy = true
        promoError = ""
        Task {
            try? await Task.sleep(for: .milliseconds(850))
            promoBusy = false
            if code.hasPrefix("CHEIN") {
                promo = code
                toast(L11TextPair.text(lang, zh: "优惠码已生效", en: "Promo code applied"), haptic: .success)
            } else {
                promoError = L11TextPair.text(lang, zh: "优惠码无效或已过期", en: "Promo code invalid or expired")
                pulse(.error)
            }
        }
    }

    func clearPromo() {
        promo = ""
        promoDraft = ""
        promoError = ""
        pulse(.selection)
    }

    /// v1 takes no payment. Previews and the review host keep the prototype pay sheet.
    var acceptsPayment: Bool { !CheinData.liveFlag }

    func beginPay(lang: CheinLang) {
        guard checkoutState != "missing-param", !payBusy else { return }
        if picked.count < need {
            triedParticipants = true
            sheet = .participants
            pulse(.warning)
            return
        }
        if consent == false {
            toast(L11TextPair.text(lang, zh: "请先勾选信息共享同意", en: "Check the box to allow info sharing first"), haptic: .warning)
            return
        }
        if checkoutState == "nonrefundable" && nonrefConfirmed == false {
            dialog = .nonrefundable
            pulse(.warning)
            return
        }
        if quote.total <= 0 {
            showSuccessPreview(free: true)
            return
        }
        guard acceptsPayment else { return }
        sheet = .pay
        pulse(.medium)
    }

    func confirmNonrefundable() {
        nonrefConfirmed = true
        dialog = nil
        guard acceptsPayment else { return }
        sheet = .pay
        pulse(.medium)
    }

    func stopPaymentPreview() {
        guard let task = paymentTask else { return }
        task.cancel()
        paymentTask = nil
        if sheet == .result { sheet = nil }
    }

    @MainActor func confirmPayment() {
        guard CheinAgeGate.enter(.paidOrders) else { return } // AgePolicy: no-op for adults
        guard sheet == .pay, !payBusy else { return }
        showSuccessPreview(free: false)
    }

    private func showSuccessPreview(free: Bool) {
        payPhase = .loading
        sheet = .result
        paymentTask = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(free ? 1000 : 1400))
            try Task.checkCancellation()
            payPhase = .ok
            pulse(.success)
            try await Task.sleep(for: .milliseconds(free ? 1100 : 1200))
            try Task.checkCancellation()
            goSuccess()
        }
    }

    func failPayment() {
        guard sheet == .pay, !payBusy else { return }
        payPhase = .loading
        sheet = .result
        paymentTask = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(1100))
            try Task.checkCancellation()
            payPhase = .fail
            pulse(.error)
            try await Task.sleep(for: .milliseconds(1600))
            try Task.checkCancellation()
            sheet = nil
            checkoutState = "submit-failed"
        }
    }

    func unknownPayment() {
        guard sheet == .pay, !payBusy else { return }
        payPhase = .loading
        sheet = .result
        paymentTask = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(1300))
            try Task.checkCancellation()
            sheet = nil
            paymentTask = Task { @MainActor in
                try await Task.sleep(for: .milliseconds(320))
                try Task.checkCancellation()
                paymentTask = nil
                dialog = .pendingPay
                pulse(.warning)
            }
        }
    }

    func cancelPayment(lang: CheinLang) {
        stopPaymentPreview()
        sheet = nil
        toast(L11TextPair.text(lang, zh: "您已取消支付", en: "You canceled the payment"), haptic: .warning)
    }

    private func goSuccess() {
        let total = quote.total
        successAid = aid
        successTid = tid
        successQty = qty
        successTotal = total
        successState = total > 0 ? "normal" : "free"
        sheet = nil
        dialog = nil
        let next = L11Dest("checkout-success", state: successState, params: [
            "aid": aid, "tid": tid, "qty": "\(qty)", "total": "\(total)"
        ])
        paymentTask = Task { @MainActor in
            // The prototype closes the result sheet first, then pushes 260 ms later.
            try await Task.sleep(for: .milliseconds(260))
            try Task.checkCancellation()
            paymentTask = nil
            path.append(next)
            pulse(.success)
        }
    }

    func joinWaitlist(lang: CheinLang) {
        waitlist = .waiting
        checkoutState = "waitlist"
        toast(L11TextPair.text(lang, zh: "已加入候补", en: "Added to waitlist"), haptic: .success)
    }

    func refreshWaitlist(lang: CheinLang) {
        waitlist = .offered
        checkoutState = "offered"
        offerSeconds = 15 * 60
        toast(L11TextPair.text(lang, zh: "有名额了，已为你保留", en: "A spot opened up and it's reserved for you"), haptic: .success)
    }

    func leaveWaitlist(lang: CheinLang) {
        waitlist = .left
        checkoutState = "sold-out"
        dialog = nil
        toast(L11TextPair.text(lang, zh: "已退出候补", en: "Left the waitlist"), haptic: .warning)
    }

    func openCheckoutFromActivity(lang: CheinLang) {
        guard selectedTicket.isEmpty == false else {
            ticketAttention = true
            ticketScroll += 1
            toast(L11TextPair.text(lang, zh: "请先选择票种", en: "Choose a ticket type first"), haptic: .warning)
            return
        }
        let chosen = selectedTicket
        let from = aid
        applyCheckout("normal")
        aid = from
        tid = chosen
        go(CheinLink.to("checkout"))
    }

    func pickActivityTicket(_ ticket: L11Ticket, lang: CheinLang) {
        let state = activityState
        if ticket.passed {
            toast(L11TextPair.text(lang, zh: "该场次已过", en: "This session has passed"), haptic: .warning)
            return
        }
        if ticket.left <= 0 || state == "sold-out" {
            pendingTicket = ticket.id
            dialog = .ticketFull
            pulse(.warning)
            return
        }
        if state == "joined" {
            toast(L11TextPair.text(lang, zh: "您已报名该活动", en: "You've already signed up for this event"), haptic: .warning)
            return
        }
        if state == "ended" {
            toast(L11TextPair.text(lang, zh: "活动已结束", en: "Event ended"), haptic: .warning)
            return
        }
        if state == "cancelled" {
            toast(L11TextPair.text(lang, zh: "活动已取消", en: "Event canceled"), haptic: .warning)
            return
        }
        selectedTicket = ticket.id
        ticketAttention = false
        pulse(.selection)
    }

    func joinWaitlistFromActivity() {
        dialog = nil
        let chosen = pendingTicket.isEmpty ? "stu" : pendingTicket
        let from = aid
        applyCheckout("sold-out")
        aid = from
        if activity.tickets.contains(where: { $0.id == chosen }) { tid = chosen } else { tid = activity.tickets[0].id }
        go(CheinLink.to("checkout"), state: "sold-out")
    }

    func submitReview(lang: CheinLang) {
        let text = reviewText.trimmingCharacters(in: .whitespacesAndNewlines)
        if reviewRating == 0 {
            toast(L11TextPair.text(lang, zh: "请先选择评分", en: "Choose a rating first"), haptic: .warning)
            return
        }
        if text.isEmpty {
            toast(L11TextPair.text(lang, zh: "写几句真实体验吧", en: "Write a few lines about your real experience"), haptic: .warning)
            return
        }
        reviewBusy = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            extraComments.insert(
                L11Comment(id: "new-\(extraComments.count)", name: CheinCopy(zh: "林野", en: "Lin Ye"), time: CheinCopy(zh: "刚刚", en: "Just now"), rating: reviewRating, text: CheinCopy(zh: text, en: text)),
                at: 0
            )
            reviewBusy = false
            reviewText = ""
            reviewRating = 0
            reviewImages = 0
            sheet = nil
            toast(L11TextPair.text(lang, zh: "评价已发布", en: "Review posted"), haptic: .success)
        }
    }

    func submitOwnerCancel(lang: CheinLang) {
        let reason = cancelReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard reason.isEmpty == false else {
            toast(L11TextPair.text(lang, zh: "请填写取消原因", en: "Enter a reason for canceling"), haptic: .warning)
            return
        }
        dialog = .ownerConfirm
        pulse(.warning)
    }

    func confirmOwnerCancel() {
        dialog = nil
        ownerBusy = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            ownerBusy = false
            ownerForm = false
            cancelReason = ""
            dialog = .ownerDone
            pulse(.warning)
        }
    }

    func finishOwnerCancel() {
        dialog = nil
        activityState = "cancelled"
        pulse(.success)
    }

    var participantFormComplete: Bool {
        formName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false && validPhone(formPhone)
    }

    func participantMissing(lang: CheinLang) -> String {
        if formName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return L11TextPair.text(lang, zh: "请填写姓名", en: "Enter your name")
        }
        return L11TextPair.text(lang, zh: "请输入 11 位手机号", en: "Enter an 11-digit phone number")
    }

    func beginAddParticipant() {
        editingID = nil
        formName = ""
        formPhone = ""
        sheet = .participantForm
        pulse(.light)
    }

    func beginEditParticipant(_ id: String) {
        editingID = id
        let person = participants.first { $0.id == id }
        formName = person?.name ?? ""
        formPhone = person?.phone ?? ""
        sheet = .participantForm
        pulse(.selection)
    }

    func saveParticipant(lang: CheinLang) {
        let name = String(formName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20))
        let phone = formPhone.replacingOccurrences(of: " ", with: "")
        guard name.isEmpty == false, validPhone(phone) else { return }
        if let editingID, let index = participants.firstIndex(where: { $0.id == editingID }) {
            participants[index].name = name
            participants[index].phone = phone
            sheet = nil
            toast(L11TextPair.text(lang, zh: "已保存", en: "Saved"), haptic: .success)
        } else {
            let id = "p\(Int(Date().timeIntervalSince1970 * 1000))"
            participants.append(L11Participant(id: id, name: name, phone: phone))
            if picked.count < need { picked.append(id) }
            if participantState == "empty" { participantState = "normal" }
            sheet = nil
            toast(L11TextPair.text(lang, zh: "已新增参与人", en: "Participant added"), haptic: .success)
        }
    }

    func deleteEditingParticipant(lang: CheinLang) {
        guard let editingID else { return }
        participants.removeAll { $0.id == editingID }
        picked.removeAll { $0 == editingID }
        dialog = nil
        sheet = nil
        toast(L11TextPair.text(lang, zh: "已删除", en: "Deleted"), haptic: .warning)
    }

    func shortfallLine(_ count: Int, lang: CheinLang) -> String {
        switch count {
        case 1:
            return L11TextPair.text(lang, zh: "还差 1 位参与人", en: "Need 1 participant")
        case 2:
            return L11TextPair.text(lang, zh: "还差 2 位参与人", en: "Need 2 participants")
        default:
            return L11TextPair.text(lang, zh: "还差 \(count) 位参与人", en: count == 1 ? "Need 1 participant" : "Need \(count) participants")
        }
    }

    func confirmParticipantPage(lang: CheinLang) {
        if picked.count < need {
            toast(shortfallLine(need - picked.count, lang: lang), haptic: .warning)
            return
        }
        pop()
    }

    func orderNumber(qty: Int, detailed: Bool) -> String {
        detailed ? "CY20261211\(1000 + qty)" : "CY2026121110\(qty)"
    }

    private func validPhone(_ value: String) -> Bool {
        let digits = value.replacingOccurrences(of: " ", with: "")
        guard digits.count == 11, digits.first == "1" else { return false }
        return digits.allSatisfy(\.isNumber)
    }
}
