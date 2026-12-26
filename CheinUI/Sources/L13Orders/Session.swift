import CheinRoute
import SwiftUI
import CheinDesign
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct L13Hop: Hashable, Identifiable {
    var id: String
    var state: String
    var zoom = false
    /// Prototype push params (`P.nav.push(id, params)`), forwarded to other lanes' pages.
    var params: [String: String] = [:]
}

struct L13Presented: Identifiable, Equatable {
    let id = UUID()
    let kind: L13Sheet
}

struct L13HoldAction: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let symbol: String
    let run: () -> Void
}

enum L13Sheet: String, Identifiable {
    case orderListMenu
    case orderDetailMenu
    case ticketWalletMenu
    case ticketDetailMenu
    case couponWalletMenu
    case customerService
    case map
    case share
    case refundRules
    case team
    case seats
    case stamp
    case couponRules
    case couponInfo
    case walletPass
    case companionSeats
    case squadInvite
    case seatClaim

    var id: String { rawValue }
}

struct L13Dialog {
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy
    var destructive: Bool
    var onConfirm: () -> Void
}

struct L13UndoOffer {
    var message: String
    var onUndo: () -> Void
}

enum L13Consent {
    case idle
    case saving
    case saved
    /// The save request came back refused or unknown (`order-detail` · consent-failed): on, with 重试.
    case failed
}

@MainActor
final class L13Session: ObservableObject {
    @Published var path: [L13Hop] = []
    @Published var projectDestination: L13Hop?
    var rootBack: (@MainActor () -> Void)?
    /// The page this lane was opened on.
    var rootPage: String?
    /// The app's live provider; nil in previews, CheinHost and tests (the prototype samples stay).
    let data: L13OrdersData?
    @Published var orders: [L13Order]
    /// Live wallet tickets and coupons; nil until read (and always nil without a live provider).
    @Published var liveTickets: [L13Ticket]?
    /// The last wallet read showed seats over a failed own read (already said once by `l13LoadTickets`).
    var liveTicketsOwnFailed = false
    /// The seats of the last wallet read, merged with its own tickets once they come (nil when stale). The wallet
    /// page takes them (`l13JoinedSeats`) and stores them with its shown card in one step; a newer read replaces it.
    var seatJoin: Task<[L13Ticket]?, Never>?
    var seatGeneration = 0
    /// 我的队伍 by ticket id, read after the tickets are on screen (`walletTeams`); empty in samples, whose tickets carry it.
    @Published var liveTeams: [String: L13TeamRef] = [:]
    var teamJoin: Task<Void, Never>?
    /// Counts the seat joins started, so the wallet page wakes for each (`.task(id:)`).
    @Published var seatJoinCount = 0
    @Published var liveCoupons: [L13Coupon]?

    convenience init() {
        self.init(data: CheinData.resolve(L13OrdersData.self))
    }

    /// `data`: the live provider, nil for the samples (tests pass one without registering it app-wide).
    init(data resolved: L13OrdersData?) {
        data = resolved
        orders = resolved == nil ? L13Fixtures.orders : []
        // QA-384: with live data no sample id is current; a page opened without an id shows its missing state.
        if resolved != nil {
            orderID = ""
            ticketID = ""
            couponID = ""
        }
    }
    @Published var sheetStack: [L13Presented] = []
    @Published var holdMenu: [L13HoldAction]?
    @Published var dialog: L13Dialog?
    @Published var settleTick = 0

    var sheet: L13Sheet? {
        get { sheetStack.last?.kind }
        set {
            if let newValue {
                guard sheetStack.last?.kind != newValue else { return }
                sheetStack.append(L13Presented(kind: newValue))
                pulse(.light)
                pulse(.light)
            } else if !sheetStack.isEmpty {
                sheetStack.removeLast()
            }
        }
    }
    @Published var toastText: String?
    @Published var undo: L13UndoOffer?
    @Published var mapAddress: CheinCopy?
    @Published var inviteOnly = false
    @Published var consent: L13Consent = .idle
    @Published var following = false
    @Published var passCheckedIn = false
    @Published var haptic: CheinHaptic = .selection
    @Published var hapticTick = 0

    var lang: CheinLang = .zh
    var orderID = "o1"
    var ticketID = "w1"
    var couponID = "q1"
    private var toastGeneration = 0
    private var undoTask: Task<Void, Never>?
    private var consentTask: Task<Void, Never>?

    func text(_ copy: CheinCopy) -> String { copy.text(lang) }

    func pulse(_ haptic: CheinHaptic) {
        self.haptic = haptic
        hapticTick += 1
    }

    /// Ways into 我的发票 / 申请开票: samples always; live only when the provider says invoices are open for this
    /// player (else they lead to 发票功能暂未开放).
    var invoicesOpen: Bool { data?.invoicesOpen ?? true }

    /// 刷新票夹 in the wallet menus. Live: reads the wallet again and says 票夹已是最新 only after a read that came
    /// back; a failed read keeps the page and says 刷新失败，请重试, as the pull does. Samples keep the prototype's toast.
    func refreshWalletFromMenu() {
        guard let data else {
            toast(L13Copy.walletFresh, haptic: .success)
            return
        }
        Task { @MainActor in
            let next = await self.l13LoadTickets(data)
            // Seats over a failed own read: 刷新失败 was said; 票夹已是最新 would contradict it.
            if self.liveTicketsOwnFailed { return }
            if Self.walletRefreshSucceeded(next) {
                self.toast(L13Copy.walletFresh, haptic: .success)
            } else {
                self.toast(L13Copy.refreshFailedRetry, haptic: .error)
            }
        }
    }

    static func walletRefreshSucceeded(_ state: String) -> Bool {
        state == "normal" || state == "empty"
    }

    func toast(_ copy: CheinCopy, haptic: CheinHaptic = .selection) {
        toastText = text(copy)
        pulse(haptic)
        toastGeneration += 1
        let generation = toastGeneration
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard let self, self.toastGeneration == generation else { return }
            self.toastText = nil
        }
    }

    func go(_ pageID: String, state: String = "normal", zoom: Bool = false, params: [String: String] = [:]) {
        let id = CheinLink.to(pageID)
        var carried = params
        // `P.nav.push(id, { id })`: each of this lane's item pages carries its own item, so popping back
        // to an earlier detail still shows that page's order, ticket or coupon.
        if carried["id"] == nil {
            switch id {
            case CheinLink.to("order-detail"), CheinLink.to("refund"): if !orderID.isEmpty { carried["id"] = orderID }
            case CheinLink.to("coupon-detail"): if !couponID.isEmpty { carried["id"] = couponID }
            default: break
            }
        }
        let hop = L13Hop(id: id, state: state, zoom: zoom, params: carried)
        if id == "my-projects", CheinRoute.canOpen(id) {
            projectDestination = hop
        } else {
            path.append(hop)
        }
        pulse(.light)
    }

    /// Makes the page's own item current for sheets and menus (`ctx.params.id`).
    func adopt(page: String, params: [String: String]) {
        guard let ref = params["id"], !ref.isEmpty else { return }
        switch page {
        case CheinLink.to("order-detail"), CheinLink.to("refund"): orderID = ref
        case CheinLink.to("ticket-detail"): ticketID = ref
        case CheinLink.to("coupon-detail"): couponID = ref
        default: break
        }
    }

    func back() {
        guard !path.isEmpty else {
            if let rootBack { rootBack() } else { CheinRoute.exitRoute() }
            return
        }
        let zoomed = path.last?.zoom == true
        path.removeLast()
        if zoomed { settleTick += 1 }
        pulse(.selection)
    }

    /// 去票夹 from a ticket: back when the wallet is the page below, otherwise the wallet opens on that ticket (QA-470).
    func goTickets(focus: String? = nil) {
        let wallet = CheinLink.to("ticket-wallet")
        let below = path.count > 1 ? path[path.count - 2].id : rootPage.map { CheinLink.to($0) }
        if !path.isEmpty, below == wallet { back() } else { go(wallet, params: focus.map { ["focusId": $0] } ?? [:]) }
    }

    func openHold(_ actions: [L13HoldAction]) {
        holdMenu = actions
        pulse(.medium)
    }

    func closeHold() {
        holdMenu = nil
    }

    func ask(_ dialog: L13Dialog) {
        self.dialog = dialog
        pulse(.warning)
    }

    func confirmDialog() {
        let action = dialog?.onConfirm
        dialog = nil
        action?()
    }

    func openShare() {
        sheet = .share
    }

    func openMap(_ address: CheinCopy) {
        mapAddress = address
        sheet = .map
    }

    func openInMaps(_ address: String, amap: Bool) {
        var parts = URLComponents(string: amap ? "iosamap://poi" : "https://maps.apple.com/")
        parts?.queryItems = amap
            ? [URLQueryItem(name: "sourceApplication", value: "chengyin"), URLQueryItem(name: "name", value: address)]
            : [URLQueryItem(name: "q", value: address)]
        guard let url = parts?.url else { return }
        pulse(.light)
        #if os(iOS)
        UIApplication.shared.open(url) { [weak self] opened in
            if !opened { self?.toast(L13Copy.amapMissing, haptic: .warning) }
        }
        #endif
    }

    func copyOutcome(_ value: String, _ outcome: CheinCopy) {
        #if os(iOS)
        UIPasteboard.general.string = value
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        #endif
        toast(outcome, haptic: .light)
    }

    var tickets: [L13Ticket] {
        // Live tickets arrive already locked / completed from the server facts.
        if let liveTickets { return liveTickets }
        if data != nil { return [] }
        return L13Fixtures.tickets.map { ticket in
            let status = orders.first { $0.id == ticket.orderID }?.status
            switch status {
            case .completed:
                var finished = ticket
                finished.completed = true
                return finished
            case .refunding, .refunded, .pendingPayment, .cancelled, nil: break
            default: return ticket
            }
            var blocked = ticket
            blocked.locked = true
            blocked.tag = status?.text ?? L13Copy.focusMissing
            return blocked
        }
    }

    func codeBlockReason(for id: String) -> CheinCopy? {
        guard let ticket = tickets.first(where: { $0.id == id }) else { return L13Copy.focusMissing }
        // A companion seat has no entry code page: ticket-detail opens on 没找到这张票, never a code read.
        if ticket.seat { return L13Copy.focusMissing }
        if ticket.locked { return ticket.tag ?? L13Copy.focusMissing }
        return ticket.completed ? L13Copy.clearedNoCode : nil
    }

    var coupons: [L13Coupon] {
        if let liveCoupons { return liveCoupons }
        return data == nil ? L13Fixtures.coupons : []
    }

    /// The coupon with this id; samples fall back to the first sample (as before), live data to nil.
    func coupon(_ id: String) -> L13Coupon? {
        if let found = coupons.first(where: { $0.id == id }) { return found }
        return data == nil ? L13Fixtures.coupon(id) : nil
    }

    /// The ticket / coupon sheets and menus act on (`ticketID` / `couponID`). They only open from a shown item.
    /// QA-384: with live data only that very ticket / coupon, else nil (never a sample, never another one).
    /// Samples keep their fallback for the review pictures.
    var currentTicket: L13Ticket? {
        if let found = tickets.first(where: { $0.id == ticketID }) { return found }
        guard data == nil else { return nil }
        return tickets.first ?? L13Fixtures.ticket(ticketID)
    }
    var currentCoupon: L13Coupon? { coupon(couponID) }

    /// QA-384 / QA-385: 查看记录 and 开始游戏 open the play of this registration (`play-session`): its play
    /// (`activityId` / `topicId`) with its id and title.
    func openPlay(_ ticket: L13Ticket) {
        ticketID = ticket.id
        go(CheinLink.to("play-session"), params: Self.playParams(ticket))
    }

    /// `play-session` params for 开始游戏 / 查看记录. A companion seat opens its play by `activityId` / `topicId` only:
    /// no registration and no wallet id (the play page asks the server for the seat).
    static func playParams(_ ticket: L13Ticket) -> [String: String] {
        if ticket.seat {
            var params = ticket.play.filter { $0.key == "activityId" || $0.key == "topicId" }
            if !params.isEmpty { params["title"] = ticket.title.zh }
            return params
        }
        return ticket.play.merging(["id": ticket.id, "title": ticket.title.zh]) { kept, _ in kept }
    }

    /// QA-384: 开始游戏 and a finished ticket's 查看记录 open its play; live without a play entry there is none (no button).
    func opensRecord(_ ticket: L13Ticket) -> Bool {
        // A seat opens only with a plain-digit owner (`L13CompanionSeat.play`), samples or not.
        if ticket.seat { return !Self.playParams(ticket).isEmpty }
        return data == nil || !ticket.play.isEmpty
    }

    /// QA-385: what the order's 查看记录 opens (`play-session` params), nil for no button. Live: only an order the app
    /// found a play for (`ProfileOrderRecordSection.scope(for:)`). Samples carry no play and keep the button of the
    /// pictures, except once the pass has left the wallet.
    func recordParams(for order: L13Order, walletExpired: Bool) -> [String: String]? {
        if data != nil {
            guard !order.play.isEmpty else { return nil }
        } else if walletExpired {
            return nil
        }
        return order.play.merging(["id": order.id, "title": order.title.zh]) { kept, _ in kept }
    }

    /// The order with this id (default `orderID`). QA-384: with live data only that very order, nil while it is
    /// not read yet or not found. Samples keep their fallback for the review pictures.
    func order(id: String? = nil) -> L13Order? {
        let wanted = id ?? orderID
        if let found = orders.first(where: { $0.id == wanted }) { return found }
        guard data == nil else { return nil }
        return L13Fixtures.order(wanted, in: orders)
    }

    func updateOrder(_ id: String, _ change: (inout L13Order) -> Void) {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { return }
        change(&orders[index])
    }

    func deleteOrder(_ id: String) {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { return }
        let removed = orders.remove(at: index)
        pulse(.medium)
        offerUndo(L13Copy.deleted) { [weak self] in
            guard let self else { return }
            let insert = min(index, self.orders.count)
            self.orders.insert(removed, at: insert)
            self.pulse(.light)
        }
    }

    func pinOrder(_ id: String) {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { return }
        let order = orders.remove(at: index)
        orders.insert(order, at: 0)
        toast(L13Copy.pinned, haptic: .light)
    }

    func offerUndo(_ copy: CheinCopy, restore: @escaping () -> Void) {
        undo = nil
        undoTask?.cancel()
        self.undo = L13UndoOffer(message: text(copy), onUndo: restore)
        undoTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.undo = nil
        }
    }

    func takeUndo() {
        undoTask?.cancel()
        let action = undo?.onUndo
        undo = nil
        action?()
    }

    func toggleConsent(orderID: String? = nil) {
        if consent == .saving { return }
        if consent == .saved || consent == .failed {
            let wasSaved = consent == .saved
            consentTask?.cancel()
            consent = .idle
            if wasSaved {
                if let data, let orderID {
                    Task { _ = await data.setEventMessages(orderID: orderID, on: false) }
                }
                toast(L13Copy.unsubscribed, haptic: .selection)
            }
            return
        }
        saveConsent(orderID: orderID)
    }

    /// Saves 接收活动消息 = on. Live: the app's consent write; a refused or unknown result is `failed` (重试).
    func saveConsent(orderID: String? = nil) {
        if consent == .saving { return }
        consent = .saving
        pulse(.selection)
        consentTask?.cancel()
        let data = self.data
        consentTask = Task { [weak self] in
            var result: L13WriteResult?
            if let data, let orderID {
                result = await data.setEventMessages(orderID: orderID, on: true)
            }
            if result == nil {
                try? await Task.sleep(nanoseconds: 800_000_000)
            }
            guard let self, !Task.isCancelled, self.consent == .saving else { return }
            switch result {
            case .none, .some(.done):
                self.consent = .saved
                self.pulse(.success)
            case .some(.needsSignIn):
                self.consent = .failed
                self.go("login")
            default:
                self.consent = .failed
                self.pulse(.error)
            }
        }
    }

    func toggleFollow() {
        following.toggle()
        toast(following ? L13Copy.followed : L13Copy.unfollowed, haptic: following ? .success : .selection)
    }

    func toggleInvite() {
        inviteOnly.toggle()
        toast(inviteOnly ? L13Copy.inviteNext : L13Copy.openNext, haptic: .selection)
    }
}
