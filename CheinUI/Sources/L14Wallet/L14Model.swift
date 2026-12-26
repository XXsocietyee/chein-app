import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

enum L14Tone {
    case ok, warn, err, mute
}

enum L14TitleKind: Equatable {
    case company, personal
}

enum L14PointLink: Equatable {
    case order(String)
    case coupon
    case dismiss
}

enum L14Sheet: String, Identifiable {
    case more
    case support
    case pickTitle
    case send
    case point
    case withdrawal
    case stages
    var id: String { rawValue }
}

enum L14Dialog: Identifiable, Equatable {
    case withdrawInvoice(String)
    case deleteTitle(String)

    var id: String {
        switch self {
        case .withdrawInvoice(let id): return "wi-\(id)"
        case .deleteTitle(let id): return "dt-\(id)"
        }
    }
}

struct L14Route: Equatable {
    let token: Int
    var pageID: String
    var state: String
    var invoiceID: String
    var titleID: String?
    var params: [String: String] = [:]
}

struct L14Title: Identifiable, Equatable {
    let id: String
    var kind: L14TitleKind
    var nameZH: String
    var nameEN: String
    var masked: String?
    var isDefault: Bool

    func name(_ lang: CheinLang) -> String { lang == .en ? nameEN : nameZH }
}

struct L14InvoiceOrder: Equatable {
    let name: CheinCopy
    let amount: Double
    /// Live order id for 订单详情; nil for sample rows.
    var orderID: String? = nil
}

struct L14Invoice: Identifiable, Equatable {
    let id: String
    var status: String
    var key: String
    var titleID: String
    var created: CheinCopy
    var issuer: CheinCopy
    var orders: [L14InvoiceOrder]
    var total: Double
    var invoiceNo: String?
    var issued: CheinCopy?
    var reason: CheinCopy?
    /// Live: the title as the application recorded it (the saved title may since have changed or gone).
    var title: L14Title? = nil
    /// Live: the application's order count (list rows may arrive without their orders).
    var orderCount: Int? = nil
}

struct L14ApplyOrder: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let amount: Double
}

struct L14ApplyGroup: Identifiable, Equatable {
    let id: String
    let name: CheinCopy?
    let blocked: Bool
    let rows: [L14ApplyOrder]
}

struct L14Point: Identifiable, Equatable {
    let id: String
    let reason: CheinCopy
    let time: CheinCopy
    let delta: Int
    let after: Int
    let link: L14PointLink
    /// Live rows can lack the change or the balance; those read as a dash, never zero.
    var deltaKnown = true
    var afterKnown = true
}

struct L14PointGroup: Identifiable, Equatable {
    let id: String
    let month: CheinCopy
    var rows: [L14Point]
    /// The month the group's rows share (`yyyy-MM` or "other"); `id` stays unique when a month repeats (QA-150).
    var monthKey: String? = nil
}

struct L14Withdrawal: Identifiable, Equatable {
    let id: String
    let time: String
    let amount: Double
    let status: Int
    /// Live rows without a received amount read as a dash.
    var amountKnown = true
}

enum L14Money {
    static func full(_ value: Double) -> String {
        String(format: "¥%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func trim(_ value: Double) -> String {
        if value.rounded() == value {
            return "¥\(Int(value))"
        }
        return full(value)
    }
}

enum L14Fixture {
    static let fallbackNumber = "26312000000041183572"
    static let supportName = "城瘾客服"

#if DEBUG
    static let titles: [L14Title] = [
        L14Title(id: "h1", kind: .company, nameZH: L14Copy.companyName.zh, nameEN: L14Copy.companyName.en, masked: "9131********2X3X", isDefault: true),
        L14Title(id: "h2", kind: .personal, nameZH: L14Copy.explorer.zh, nameEN: L14Copy.explorer.en, masked: nil, isDefault: false)
    ]

    static let invoices: [L14Invoice] = [
        L14Invoice(id: "i1", status: "SUBMITTED", key: "ing", titleID: "h1", created: CheinCopy(zh: "12月10日 20:14", en: "Dec 10 20:14"), issuer: L14Copy.bundClub, orders: [L14InvoiceOrder(name: L14Copy.adultBund, amount: 136)], total: 136, invoiceNo: nil, issued: nil, reason: nil),
        L14Invoice(id: "i2", status: "ISSUED", key: "issued", titleID: "h1", created: CheinCopy(zh: "12月2日 18:30", en: "Dec 2 18:30"), issuer: L14Copy.cheinOfficial, orders: [L14InvoiceOrder(name: L14Copy.adultMidlife, amount: 39), L14InvoiceOrder(name: L14Copy.foodPass, amount: 39)], total: 78, invoiceNo: fallbackNumber, issued: CheinCopy(zh: "12月3日 10:22", en: "Dec 3 10:22"), reason: nil),
        L14Invoice(id: "i3", status: "REJECTED", key: "rejected", titleID: "h2", created: CheinCopy(zh: "11月26日 09:12", en: "Nov 26 09:12"), issuer: L14Copy.creekPhoto, orders: [L14InvoiceOrder(name: L14Copy.familyFilm, amount: 98)], total: 98, invoiceNo: nil, issued: nil, reason: L14Copy.fallbackReason),
        L14Invoice(id: "i4", status: "CANCELLED", key: "cancelled", titleID: "h2", created: CheinCopy(zh: "11月20日 15:47", en: "Nov 20 15:47"), issuer: L14Copy.cheinOfficial, orders: [L14InvoiceOrder(name: L14Copy.prefabPass, amount: 29)], total: 29, invoiceNo: nil, issued: nil, reason: nil),
        L14Invoice(id: "i5", status: "PAUSED", key: "paused", titleID: "h1", created: CheinCopy(zh: "11月22日 11:05", en: "Nov 22 11:05"), issuer: L14Copy.cheinOfficial, orders: [L14InvoiceOrder(name: L14Copy.heatTicket, amount: 59)], total: 59, invoiceNo: nil, issued: nil, reason: nil)
    ]

    static let applyGroups: [L14ApplyGroup] = [
        L14ApplyGroup(id: "g1", name: L14Copy.bundClub, blocked: false, rows: [
            L14ApplyOrder(id: "o1", name: L14Copy.adultBund, amount: 126)
        ]),
        L14ApplyGroup(id: "g2", name: L14Copy.cheinOfficial, blocked: false, rows: [
            L14ApplyOrder(id: "o5", name: L14Copy.adultMidlife, amount: 39),
            L14ApplyOrder(id: "o3x", name: L14Copy.foodPass, amount: 39),
            L14ApplyOrder(id: "o10", name: L14Copy.filmPack, amount: 25)
        ]),
        L14ApplyGroup(id: "g3", name: nil, blocked: true, rows: [
            L14ApplyOrder(id: "o4", name: L14Copy.heatTicket, amount: 59)
        ])
    ]

    static let recentPoints: [L14PointGroup] = [
        L14PointGroup(id: "2026-12", month: L14Copy.dec2026, rows: [
            L14Point(id: "p1", reason: CheinCopy(zh: "完成「外滩夜行」通关奖励", en: "Completion reward for “Bund Night Walk”"), time: CheinCopy(zh: "12月10日 21:40", en: "Dec 10, 21:40"), delta: 120, after: 1280, link: .dismiss),
            L14Point(id: "p2", reason: CheinCopy(zh: "订单抵扣 · 外滩夜行", en: "Order discount · Bund night walk"), time: CheinCopy(zh: "12月10日 19:01", en: "Dec 10, 19:01"), delta: -1000, after: 1160, link: .order("o1")),
            L14Point(id: "p3", reason: CheinCopy(zh: "每日探索签到", en: "Daily explore check-in"), time: CheinCopy(zh: "12月9日 08:12", en: "Dec 9, 08:12"), delta: 5, after: 2160, link: .dismiss),
            L14Point(id: "p4", reason: CheinCopy(zh: "邀请好友「阿柚」注册", en: "Invite friend \"A-You\" to sign up"), time: CheinCopy(zh: "12月6日 13:30", en: "Dec 6, 13:30"), delta: 200, after: 2155, link: .dismiss)
        ]),
        L14PointGroup(id: "2026-11", month: L14Copy.nov2026, rows: [
            L14Point(id: "p5", reason: CheinCopy(zh: "退款返还 · 反预制人生实验", en: "Refund · Anti-Prefab Life Experiment"), time: CheinCopy(zh: "11月30日 16:20", en: "Nov 30, 16:20"), delta: 300, after: 1955, link: .order("o6")),
            L14Point(id: "p6", reason: CheinCopy(zh: "兑换城市印章「外白渡桥」", en: "Redeem city stamp \"Waibaidu Bridge\""), time: CheinCopy(zh: "11月24日 19:44", en: "Nov 24, 19:44"), delta: -300, after: 1655, link: .coupon),
            L14Point(id: "p7", reason: CheinCopy(zh: "帖文获得 10 个赞", en: "Post got 10 likes"), time: CheinCopy(zh: "11月21日 22:03", en: "Nov 21, 22:03"), delta: 10, after: 1955, link: .dismiss),
            L14Point(id: "p8", reason: CheinCopy(zh: "首次完成城市定向", en: "First City Orienteering completed"), time: CheinCopy(zh: "11月18日 12:10", en: "Nov 18, 12:10"), delta: 500, after: 1945, link: .dismiss)
        ])
    ]

    static let olderPoints = L14PointGroup(id: "2026-10", month: L14Copy.oct2026, rows: [
        L14Point(id: "p9", reason: CheinCopy(zh: "新人注册礼", en: "New-user welcome gift"), time: CheinCopy(zh: "10月31日 09:00", en: "Oct 31, 09:00"), delta: 1000, after: 1445, link: .dismiss),
        L14Point(id: "p10", reason: CheinCopy(zh: "完善个人资料", en: "Complete your profile"), time: CheinCopy(zh: "10月31日 09:06", en: "Oct 31, 09:06"), delta: 50, after: 1495, link: .dismiss),
        L14Point(id: "p11", reason: CheinCopy(zh: "兑换「胶片冲洗 9 折」", en: "Redeem \"10% off film developing\""), time: CheinCopy(zh: "10月31日 20:10", en: "Oct 31, 20:10"), delta: -50, after: 1445, link: .coupon)
    ])

    static let withdrawals: [L14Withdrawal] = [
        L14Withdrawal(id: "x1", time: "2026-12-08 14:22", amount: 320, status: 0),
        L14Withdrawal(id: "x2", time: "2026-12-01 09:10", amount: 500, status: 1),
        L14Withdrawal(id: "x3", time: "2026-11-20 18:45", amount: 88, status: 2),
        L14Withdrawal(id: "x4", time: "2026-11-02 11:31", amount: 1200, status: 1)
    ]

    static let olderWithdrawals: [L14Withdrawal] = [
        L14Withdrawal(id: "x5", time: "2026-10-15 10:02", amount: 260, status: 1),
        L14Withdrawal(id: "x6", time: "2026-09-30 21:47", amount: 150, status: 1)
    ]
#else
    /// Release draws no sample: a live provider is registered at launch, and without one the pages stay empty.
    static let titles: [L14Title] = []
    static let invoices: [L14Invoice] = []
    static let applyGroups: [L14ApplyGroup] = []
    static let recentPoints: [L14PointGroup] = []
    static let olderPoints = L14PointGroup(id: "older", month: CheinCopy(zh: "", en: ""), rows: [])
    static let withdrawals: [L14Withdrawal] = []
    static let olderWithdrawals: [L14Withdrawal] = []
#endif

    static let withdrawable = 320.0
    static let pendingSettlement = 128.5
    static let lifetimeEarnings = 1688.0
    static let successFallbackCount = 1
    static let successFallbackAmount = 126.0
}

@MainActor
final class L14Session: ObservableObject {
    /// Live data when the app registered it (`CheinData`); nil keeps the sample data (previews, CheinHost, tests).
    let live: L14WalletData?
    var isLive: Bool { live != nil }
    @Published var applyGroups: [L14ApplyGroup]
    @Published var liveDetail: L14Invoice?
    @Published var livePoints: [L14PointGroup]?
    @Published var pointLimit = 20
    @Published var liveWithdrawals: [L14Withdrawal]?
    @Published var liveWithdrawalsMore = false
    @Published var appliedInvoiceID: String?
    @Published var appliedCount = 0
    @Published var appliedTotal = 0.0
    var liveOverviewLoaded = false
    @Published var lang: CheinLang
    @Published var routes: [L14Route]
    // Only while adding a title from the current title list. Never cache the tax ID.
    var newTitleDraft: (name: String, company: Bool, isDefault: Bool)?
    /// The server refused the tax ID on the last title save (`INVOICE_TAX_NO_INVALID`): 税号 shows its inline error.
    @Published var titleTaxRejected = false
    @Published var titles: [L14Title]
    @Published var invoices: [L14Invoice]
    @Published var selectedTitleID: String
    @Published var selectedOrders: Set<String> = []
    @Published var issuerID: String?
    @Published var invoiceTab = 0
    @Published var pointFilter = 0
    @Published var showOlderPoints = false
    @Published var loadingOlderPoints = false
    @Published var showOlderWithdrawals = false
    @Published var loadingOlderWithdrawals = false
    @Published var pickedPointID: String?
    @Published var pickedWithdrawID = "x1"
    #if DEBUG
    @Published var email = "tanxz@example.com"
    #else
    @Published var email = ""
    #endif
    @Published var showContact = false
    /// The organiser / merchant who settles this player's earnings offline (OD #41). Samples carry one;
    /// live has no counterpart read yet, so the page shows no withdrawal entry.
    @Published var counterpart: L14Counterpart?
    @Published var sheet: L14Sheet?
    /// Sheets a newer one has covered. The covered sheet scales back to 0.92.
    @Published var sheetBehind: [L14Sheet] = []
    @Published var dialog: L14Dialog?
    /// True while the top page arrived by a push. Back flips it so the slide reverses.
    @Published var pushing = true
    @Published var toastText: String?
    @Published var toastID = 0
    @Published var lastLink = ""
    @Published var submitNonce = 0
    @Published var successTick = 0
    @Published var warningTick = 0
    @Published var errorTick = 0
    @Published var selectionTick = 0
    @Published var lightTick = 0
    @Published var didOpenCS = false
    /// Prototype `data-busy` waits 900ms, then applies the outcome.
    @Published var busyKey: String?
    /// Live writes still waiting for their answer, as "cancel:<id>" / "delete:<id>". The same write for the same
    /// id is never sent a second time while one runs (a second 撤回 or 删除 confirm sends nothing).
    var writesInFlight: Set<String> = []
    /// True for the copy drawn under an edge swipe. It never starts timers or opens layers.
    var isPeek = false

    private var routeSeq: Int
    private var titleSeq = 10

    convenience init(pageID: String, state: String, lang: CheinLang, params: [String: String] = [:]) {
        self.init(pageID: pageID, state: state, lang: lang, params: params, data: CheinData.resolve(L14WalletData.self))
    }

    /// `data`: the live provider, nil for the samples (tests pass one without registering it app-wide).
    init(pageID: String, state: String, lang: CheinLang, params: [String: String], data live: L14WalletData?) {
        self.live = live
        self.lang = lang
        if live != nil { email = "" }
        var titleID: String? = pageID == "invoice-title-edit" ? params["id"] : nil
        if live == nil, pageID == "invoice-title-edit", state == "edit", titleID == nil {
            titleID = "h1"
        }
        let fallbackID = live == nil ? "i1" : ""
        let invoiceID = pageID == "invoice-detail" ? (params["id"] ?? fallbackID) : fallbackID
        routeSeq = 1
        let entry = live == nil ? state : L14Session.liveEntryState(pageID: pageID, state: state, overviewLoaded: false)
        routes = [L14Route(token: 1, pageID: pageID, state: entry, invoiceID: invoiceID, titleID: titleID, params: params)]
        titles = live == nil ? L14Fixture.titles : []
        invoices = live == nil ? L14Fixture.invoices : []
        applyGroups = live == nil ? L14Fixture.applyGroups : []
        counterpart = live == nil ? L14Fixture.counterpart : nil
        selectedTitleID = live == nil ? (L14Fixture.titles.first(where: \.isDefault)?.id ?? "h1") : ""
        if live == nil { seedApply(pageID: pageID, params: params) }
    }

    /// invoice-apply opened from an order (`params.order`) starts with that order ticked, like the prototype's
    /// `AP.sel.o1 = true; AP.issuer = 'g1'` — only when nothing is selected yet.
    func seedApply(pageID: String, params: [String: String]) {
        guard pageID == "invoice-apply", params["order"] != nil, selectedOrders.isEmpty else { return }
        selectedOrders = ["o1"]
        issuerID = "g1"
    }

    var route: L14Route { routes[routes.count - 1] }

    /// A read-only copy one page down the stack, drawn under the edge swipe (proto.js paints the previous
    /// screen at −30% sliding to 0 and brightening as the finger moves).
    func peek() -> L14Session? {
        peek(keeping: routes.count - 1)
    }

    /// The same read-only copy cut after the first `count` pages (QA-111: the page under a system push).
    func peek(keeping count: Int) -> L14Session? {
        guard count > 0, routes.count > count else { return nil }
        let copy = L14Session(pageID: route.pageID, state: route.state, lang: lang)
        copy.routes = Array(routes.prefix(count))
        copy.titles = titles
        copy.invoices = invoices
        copy.applyGroups = applyGroups
        copy.liveDetail = liveDetail
        copy.livePoints = livePoints
        copy.pointLimit = pointLimit
        copy.liveWithdrawals = liveWithdrawals
        copy.liveWithdrawalsMore = liveWithdrawalsMore
        copy.selectedTitleID = selectedTitleID
        copy.selectedOrders = selectedOrders
        copy.issuerID = issuerID
        copy.invoiceTab = invoiceTab
        copy.pointFilter = pointFilter
        copy.showOlderPoints = showOlderPoints
        copy.showOlderWithdrawals = showOlderWithdrawals
        copy.isPeek = true
        return copy
    }

    func t(_ copy: CheinCopy) -> String { copy.text(lang) }

    func say(_ copy: CheinCopy, _ haptic: CheinHaptic = .success) {
        toastText = copy.text(lang)
        toastID += 1
        chime(haptic)
    }

    func chime(_ haptic: CheinHaptic) {
        switch haptic {
        case .warning: warningTick += 1
        case .error: errorTick += 1
        case .selection: selectionTick += 1
        case .light: lightTick += 1
        default: successTick += 1
        }
    }

    func go(_ pageID: String, state: String = "normal", invoiceID: String? = nil, titleID: String? = nil, params: [String: String] = [:]) {
        lastLink = CheinLink.to(pageID)
        pushing = true
        let known = L14Wallet.pages.contains(where: { $0.id == pageID }) || CheinRoute.canOpen(pageID)
        withAnimation(known ? CheinMotion.push : CheinMotion.sheet) {
            sheet = nil
            sheetBehind.removeAll()
            dialog = nil
            guard known else { return }
            if route.pageID == "invoice-titles", pageID == "invoice-title-edit",
               state == "normal", titleID == nil, params["id"] == nil {
                newTitleDraft = newTitleDraft ?? ("", true, titles.isEmpty)
            } else {
                newTitleDraft = nil
            }
            routeSeq += 1
            let entry = live == nil ? state : L14Session.liveEntryState(pageID: pageID, state: state, overviewLoaded: liveOverviewLoaded)
            routes.append(L14Route(token: routeSeq, pageID: pageID, state: entry, invoiceID: invoiceID ?? params["id"] ?? (live == nil ? "i1" : ""), titleID: titleID, params: params))
            if live == nil { seedApply(pageID: pageID, params: params) }
        }
    }

    func back(animation: Animation? = CheinMotion.push) {
        if route.pageID != "invoice-title-edit" || routes.count == 1 { newTitleDraft = nil }
        guard routes.count > 1 else { CheinRoute.exitRoute(); return }
        pushing = false
        let apply = {
            self.sheet = nil
            self.sheetBehind.removeAll()
            self.dialog = nil
            self.routes.removeLast()
        }
        if let animation {
            withAnimation(animation) { apply() }
        } else {
            apply()
        }
    }

    /// QA-111: the host stack's system back or edge swipe popped wallet pages (`L14SystemStack`); `count` stay.
    /// The same clean-up as `back()`, without its slide (the system push animates).
    func popSystem(toCount count: Int) {
        guard count > 0, routes.count > count else { return }
        if route.pageID != "invoice-title-edit" || routes.count - count > 1 { newTitleDraft = nil }
        pushing = false
        sheet = nil
        sheetBehind.removeAll()
        dialog = nil
        routes = Array(routes.prefix(count))
    }

    func setState(_ state: String) {
        guard !routes.isEmpty else { return }
        if invoiceWriteLocked && (state == "failed" || state == "max") { return }
        if state == "signed-out" { newTitleDraft = nil }
        var copy = routes
        copy[copy.count - 1].state = state
        routes = copy
    }

    func present(_ next: L14Sheet) {
        let menu = next == .more
        withAnimation(menu ? CheinMotion.pop : CheinMotion.sheet) {
            sheetBehind.removeAll { $0 == next }
            if let current = sheet, current != .more, next != .more, current != next {
                sheetBehind.append(current)
            }
            sheet = next
        }
    }

    /// Native rule: never a sheet on top of a sheet. Closes every open sheet, then presents `next` alone
    /// once the system dismissal has run, so one `CheinSheetHost` shows (提现详情 › 对提现有疑问 › 联系客服).
    func replaceSheets(with next: L14Sheet) {
        dismissSheets()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard let self, self.sheet == nil, self.sheetBehind.isEmpty, self.dialog == nil else { return }
            self.present(next)
        }
    }

    func closeSheet(animated: Bool = true) {
        let menu = sheet == .more
        let apply = {
            if self.sheet != .more, let previous = self.sheetBehind.popLast() {
                self.sheet = previous
            } else {
                self.sheet = nil
                self.sheetBehind.removeAll()
            }
        }
        if animated {
            withAnimation(menu ? CheinMotion.pop : CheinMotion.sheet) { apply() }
        } else {
            apply()
        }
    }

    func dismissSheets() {
        withAnimation(CheinMotion.sheet) {
            sheet = nil
            sheetBehind.removeAll()
        }
    }

    func ask(_ next: L14Dialog) {
        withAnimation(CheinMotion.pop) { dialog = next }
    }

    func closeDialog() {
        withAnimation(CheinMotion.pop) { dialog = nil }
    }

    func largeTitle() -> String {
        switch route.pageID {
        case "invoice-list": return t(L14Copy.myInvoices)
        case "invoice-apply": return t(L14Copy.requestInvoice)
        case "invoice-detail": return t(L14Copy.invoiceDetails)
        case "invoice-titles": return t(L14Copy.invoiceTitles)
        // proto forms-1219g: the form (kit states and normal / edit, which map onto them) is headed 发票抬头; the
        // other states keep the nav title 编辑抬头 when editing, 新增抬头 otherwise.
        case "invoice-title-edit":
            if L14InvoiceTitleEdit.formStates.contains(route.state) { return t(L14Copy.titleFormHeading) }
            return t(editingTitle ? L14Copy.editTitleShort : L14Copy.addTitleShort)
        case "points-history": return t(L14Copy.pointsHistory)
        case "withdraw-history": return t(L14Copy.withdrawHistory)
        case "withdraw-apply": return t(L14Copy.withdraw)
        default: return ""
        }
    }

    var editingTitle: Bool {
        route.state == "edit" || route.titleID != nil
    }

    func titleLine(_ title: L14Title) -> String {
        var parts = [title.kind == .company ? t(L14Copy.company) : t(L14Copy.personal)]
        if let masked = title.masked, !masked.isEmpty { parts.append(masked) }
        if title.isDefault { parts.append(t(L14Copy.defaultMark)) }
        return parts.joined(separator: " · ")
    }

    func ordersPhrase(_ count: Int) -> String {
        if lang == .en { return count == 1 ? "1 order" : "\(count) orders" }
        return "\(count) 笔"
    }

    func ordersLong(_ count: Int) -> String {
        if lang == .en { return count == 1 ? "1 order" : "\(count) orders" }
        return "\(count) 笔订单"
    }

    func balanceLabel(_ value: Int) -> String {
        "\(t(L14Copy.balanceWord)) \(value)"
    }

    func deltaText(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "\(value)"
    }

    func filteredInvoices() -> [L14Invoice] {
        let keys: [String]?
        switch invoiceTab {
        case 1: keys = ["ing", "paused"]
        case 2: keys = ["issued"]
        case 3: keys = ["rejected"]
        case 4: keys = ["cancelled"]
        default: keys = nil
        }
        guard let keys else { return invoices }
        return invoices.filter { keys.contains($0.key) }
    }

    func withdrawInvoice(_ id: String) {
        if live != nil { liveCancel(id); return }
        guard let index = invoices.firstIndex(where: { $0.id == id }) else { return }
        var copy = invoices
        copy[index].status = "CANCELLED"
        copy[index].key = "cancelled"
        invoices = copy
        closeDialog()
        if route.state == "cancel-pending" { setState("normal") }
        say(L14Copy.withdrawnDone, .warning)
    }

    func activeTitle() -> L14Title? {
        if route.pageID == "invoice-apply", route.state == "no-title" { return nil }
        if titles.isEmpty { return nil }
        return titles.first { $0.id == selectedTitleID } ?? titles.first
    }

    var applyCount: Int {
        applyGroups.flatMap(\.rows).filter { selectedOrders.contains($0.id) }.count
    }

    var applyTotal: Double {
        applyGroups.flatMap(\.rows).filter { selectedOrders.contains($0.id) }.reduce(0) { $0 + $1.amount }
    }

    var successCount: Int {
        if live != nil { return appliedCount }
        return applyCount == 0 ? L14Fixture.successFallbackCount : applyCount
    }

    var successTotal: Double {
        if live != nil { return appliedTotal }
        return applyTotal == 0 ? L14Fixture.successFallbackAmount : applyTotal
    }

    func successMessage() -> String {
        // "1 order", never "1 orders" (ordersLong).
        let countLine = lang == .en
            ? "\(ordersLong(successCount)) · invoice amount \(L14Money.full(successTotal))"
            : "\(ordersLong(successCount)) · 开票金额 \(L14Money.full(successTotal))"
        return countLine + "\n" + t(live == nil ? L14Copy.successDetail : L14Copy.successDetailLive)
    }

    var invoiceWriteLocked: Bool {
        (route.pageID == "invoice-apply" || route.pageID == "invoice-title-edit") &&
            (route.state == "submitting" || route.state == "unknown")
    }

    func applyBlock() -> CheinCopy? {
        switch route.state {
        case "submitting": return L14Copy.processing
        case "max": return L14Copy.maxMerge
        case "failed": return L14Copy.orderChanged
        case "unknown": return L14Copy.applyUnconfirmed
        case "no-title": return L14Copy.noTitles
        case "empty": return L14Copy.pickOrders
        default: break
        }
        if activeTitle() == nil { return L14Copy.noTitles }
        if applyCount == 0 { return L14Copy.pickOrders }
        return nil
    }

    func toggleOrder(_ id: String, group: String, blocked: Bool) {
        guard !invoiceWriteLocked else { return }
        if blocked {
            say(L14Copy.issuerLater, .warning)
            return
        }
        if let issuerID, issuerID != group, !selectedOrders.isEmpty {
            say(L14Copy.separateIssuer, .warning)
            return
        }
        if selectedOrders.contains(id) { selectedOrders.remove(id) }
        else { selectedOrders.insert(id) }
        issuerID = selectedOrders.isEmpty ? nil : group
        chime(.selection)
    }

    func toggleGroup(_ group: L14ApplyGroup) {
        guard !invoiceWriteLocked else { return }
        if let issuerID, issuerID != group.id, !selectedOrders.isEmpty {
            say(L14Copy.separateIssuer, .warning)
            return
        }
        let ids = Set(group.rows.map(\.id))
        if ids.allSatisfy({ selectedOrders.contains($0) }) {
            selectedOrders.subtract(ids)
            issuerID = selectedOrders.isEmpty ? nil : issuerID
        } else {
            selectedOrders.formUnion(ids)
            issuerID = group.id
        }
        chime(.selection)
    }

    func chooseTitle(_ id: String) {
        guard !invoiceWriteLocked else { return }
        selectedTitleID = id
        closeSheet()
        if route.state == "no-title" { setState("normal") }
        say(L14Copy.titleChosen, .success)
    }

    func resetApplySelection() {
        selectedOrders = []
        issuerID = nil
        if !invoiceWriteLocked { setState("normal") }
        chime(.selection)
    }

    func beginApplySubmit() {
        if let reason = applyBlock() {
            say(reason, .warning)
            return
        }
        guard route.pageID == "invoice-apply", route.state == "normal" else { return }
        if live != nil { liveApply(); return }
        let submittedRoute = route.token
        submitNonce += 1
        let nonce = submitNonce
        setState("submitting")
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard self.submitNonce == nonce, self.route.token == submittedRoute,
                  self.route.pageID == "invoice-apply", self.route.state == "submitting" else { return }
            self.setState("success")
            self.chime(.success)
        }
    }

    /// The invoice this page opened. Live: only that very application as its own read returned it, nil while it is
    /// not read yet; no other record stands in. Samples keep their fallback for the review pictures.
    func detailInvoice() -> L14Invoice? {
        if let liveDetail, liveDetail.id == route.invoiceID { return liveDetail }
        if live != nil { return nil }
        return invoices.first { $0.id == route.invoiceID } ?? invoices.first ?? L14Fixture.invoices.first
    }

    /// 驳回原因: the server's reason; live without one the row is not shown. Samples keep the prototype's line.
    func rejectReason(_ invoice: L14Invoice) -> CheinCopy? {
        if live != nil { return invoice.reason }
        return invoice.reason ?? L14Copy.fallbackReason
    }

    /// The title an invoice was issued to: the application's own record when live, else the saved title.
    func invoiceTitle(_ invoice: L14Invoice) -> L14Title? {
        invoice.title ?? titles.first { $0.id == invoice.titleID }
    }

    /// The order an invoice's order row opens: its own id; samples fall back to the sample order `o1`; live
    /// without an id, nil (the row opens nothing and has no chevron).
    func orderTarget(_ order: L14InvoiceOrder) -> String? {
        if let id = order.orderID, !id.isEmpty { return id }
        return live != nil ? nil : "o1"
    }

    /// 抬头 of an application. Live without a title on the record: nil, the row is gone; never an invented 个人抬头.
    func titleName(_ title: L14Title?) -> String? {
        if let title { return title.name(lang) }
        return live != nil ? nil : t(L14Copy.personalTitle)
    }

    /// The invoice-list row title: the 抬头; live without one, the name of its first order (ui-3, 12-24), then its
    /// 开票单位, then 发票申请, so that no row is a dash.
    func listTitle(_ invoice: L14Invoice) -> String {
        if let name = titleName(invoiceTitle(invoice)) { return name }
        if let order = invoice.orders.first, !t(order.name).isEmpty { return t(order.name) }
        if !t(invoice.issuer).isEmpty { return t(invoice.issuer) }
        return t(L14Copy.invoiceRequest)
    }

    /// 单位 / 个人 of an application; nil (no 类型 row, no word) live when the record has no title.
    func titleKindWord(_ title: L14Title?) -> String? {
        if title == nil, live != nil { return nil }
        return t(title?.kind == .company ? L14Copy.company : L14Copy.personal)
    }

    func detailKey(for invoice: L14Invoice) -> String {
        switch route.state {
        case "issued": return "issued"
        case "rejected": return "rejected"
        case "paused": return "paused"
        case "cancelled": return "cancelled"
        default: return invoice.key
        }
    }

    func displayedNumber(for invoice: L14Invoice, key: String) -> String? {
        guard key == "issued" else { return nil }
        if live != nil { return invoice.invoiceNo }
        return invoice.invoiceNo ?? L14Fixture.fallbackNumber
    }

    func displayedIssued(for invoice: L14Invoice, key: String) -> CheinCopy? {
        guard key == "issued" else { return nil }
        if live != nil { return invoice.issued }
        return invoice.issued ?? L14Copy.fallbackIssued
    }

    /// Support sheet phone row: the system call prompt; where the device cannot call, the number goes on the clipboard.
    func callSupport() {
        dismissSheets()
        CheinSupportLine.call { [weak self] in
            self?.copyText(CheinSupportLine.digits, outcome: L14Copy.callUnavailable)
        }
    }

    /// Support sheet e-mail row: a mailto link with the address only.
    func mailSupport(_ address: String) {
        dismissSheets()
        CheinSupportMail.open(address)
    }

    func copyText(_ text: String, outcome: CheinCopy) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        say(outcome, .success)
    }

    func deleteTitle(_ id: String) {
        newTitleDraft = nil
        if live != nil { liveDeleteTitle(id); return }
        withAnimation(CheinMotion.push) {
            titles.removeAll { $0.id == id }
        }
        say(L14Copy.deleted, .warning)
        if route.pageID == "invoice-title-edit", routes.count > 1 {
            back()
            if route.pageID == "invoice-titles" { setState("normal") }
        } else {
            closeDialog()
        }
    }

    func beginTitleSave(name: String, tax: String, company: Bool, isDefault: Bool, missing: CheinCopy?) {
        guard route.pageID == "invoice-title-edit", !invoiceWriteLocked else { return }
        if let missing {
            say(missing, .warning)
            return
        }
        if live != nil { liveSaveTitle(name: name, tax: tax, company: company, isDefault: isDefault); return }
        submitNonce += 1
        let nonce = submitNonce
        let submittedRoute = route.token
        let editing = editingTitle
        let titleID = route.titleID
        setState("submitting")
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard self.submitNonce == nonce, self.route.token == submittedRoute,
                  self.route.pageID == "invoice-title-edit", self.route.state == "submitting" else { return }
            self.commitTitle(name: name, tax: tax, company: company, isDefault: isDefault, editing: editing, titleID: titleID)
        }
    }

    func commitTitle(name: String, tax: String, company: Bool, isDefault: Bool, editing: Bool, titleID: String?) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if isDefault {
            for index in titles.indices { titles[index].isDefault = false }
        }
        let masked = maskTax(tax)
        if editing, let titleID, let index = titles.firstIndex(where: { $0.id == titleID }) {
            titles[index].kind = company ? .company : .personal
            if lang == .en { titles[index].nameEN = trimmed } else { titles[index].nameZH = trimmed }
            if company {
                if let masked { titles[index].masked = masked }
            } else {
                titles[index].masked = nil
            }
            titles[index].isDefault = isDefault
        } else {
            titleSeq += 1
            titles.append(L14Title(id: "h\(titleSeq)", kind: company ? .company : .personal, nameZH: trimmed, nameEN: trimmed, masked: company ? masked : nil, isDefault: isDefault))
        }
        newTitleDraft = nil
        say(L14Copy.saved, .success)
        if routes.count > 1 {
            back()
            if route.pageID == "invoice-titles" { setState("normal") }
        } else {
            setState(editing ? "edit" : "normal")
        }
    }

    func maskTax(_ tax: String) -> String? {
        let cleaned = tax.uppercased().filter { $0.isNumber || ($0.isASCII && $0.isLetter) }
        guard cleaned.count >= 8 else { return nil }
        return "\(cleaned.prefix(4))********\(cleaned.suffix(4))"
    }

    /// Matches prototype `data-busy` (900ms, then the outcome, and only if this page is still showing).
    func afterBusy(_ key: String, _ work: @escaping () -> Void) {
        guard busyKey == nil else { return }
        busyKey = key
        let pageID = route.pageID
        let token = route.token
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard self.busyKey == key else { return }
            guard self.route.pageID == pageID, self.route.token == token else {
                self.busyKey = nil
                return
            }
            self.busyKey = nil
            work()
        }
    }

    func confirmList() {
        if live != nil { liveRecheck("list-query"); return }
        afterBusy("list-query") {
            self.setState("normal")
            self.say(L14Copy.confirmedSubmitted, .success)
        }
    }

    /// Fixture `notfound` returns to the list. A live wallet reloads from `loading` (that state is settleable; `notfound` is not).
    func recheckMissingInvoice() {
        if live != nil {
            setState("loading")
            Task { await liveLoad() }
            return
        }
        afterBusy("notfound") {
            self.setState("normal")
        }
    }

    func confirmApply() {
        guard route.pageID == "invoice-apply", route.state == "unknown" else { return }
        if live != nil { liveRecheck("apply-query"); return }
        afterBusy("apply-query") {
            guard self.route.state == "unknown" else { return }
            self.setState("success")
            self.chime(.success)
        }
    }

    func confirmTitles() {
        if live != nil { liveRecheck("titles-query"); return }
        afterBusy("titles-query") {
            self.setState("normal")
            self.newTitleDraft = nil
            self.say(L14Copy.saveConfirmed, .success)
        }
    }

    func confirmEdit() {
        guard route.pageID == "invoice-title-edit", route.state == "unknown" else { return }
        if live != nil { liveRecheck("edit-query"); return }
        afterBusy("edit-query") {
            guard self.route.state == "unknown" else { return }
            self.newTitleDraft = nil
            self.say(L14Copy.saveConfirmed, .success)
            if self.routes.count > 1 { self.back() } else { self.setState("normal") }
        }
    }

    func refreshPending() {
        if live != nil { liveRefreshPending(); return }
        afterBusy("refresh") {
            self.setState("cancelled")
            self.say(L14Copy.withdrawConfirmed, .success)
        }
    }

    func retryPage() {
        if live != nil { liveRetry(); return }
        afterBusy("retry") {
            self.setState("normal")
            self.chime(.success)
        }
    }

    func savePDF() { say(L14Copy.pdfSaved, .success) }

    func sendEmail() {
        afterBusy("send") {
            if self.sheet == .send { self.closeSheet() }
            self.say(L14Copy.emailSent, .success)
        }
    }

    func pointGroups() -> [L14PointGroup] {
        // QA-150: live rows are filtered first and then windowed, so 获得 / 使用 show their first 20 matches and
        // 加载更多 reveals more of them; windowing first could leave a filtered window empty while matches remain.
        if let livePoints { return livePointWindow(filteredPoints(livePoints)) }
        if live != nil { return [] }
        var groups = L14Fixture.recentPoints
        if showOlderPoints { groups.append(L14Fixture.olderPoints) }
        return filteredPoints(groups)
    }

    /// The 全部 / 获得 / 使用 segment applied to month groups; a group with no matching row is dropped.
    func filteredPoints(_ groups: [L14PointGroup]) -> [L14PointGroup] {
        groups.compactMap { group in
            let rows = group.rows.filter { row in
                switch pointFilter {
                case 1: return row.delta > 0
                case 2: return row.delta < 0
                default: return true
                }
            }
            guard !rows.isEmpty else { return nil }
            var copy = group
            copy.rows = rows
            return copy
        }
    }

    func pickedPoint() -> L14Point? {
        let all = (livePoints ?? (live != nil ? [] : L14Fixture.recentPoints + [L14Fixture.olderPoints])).flatMap(\.rows)
        return all.first { $0.id == pickedPointID }
    }

    func loadOlderPoints() {
        guard !showOlderPoints, !loadingOlderPoints else { return }
        if let livePoints { revealMorePoints(livePoints); return }
        loadingOlderPoints = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self.showOlderPoints = true
            self.loadingOlderPoints = false
            self.chime(.selection)
        }
    }

    func withdrawals() -> [L14Withdrawal] {
        if let liveWithdrawals { return liveWithdrawals }
        if live != nil { return [] }
        return showOlderWithdrawals ? L14Fixture.withdrawals + L14Fixture.olderWithdrawals : L14Fixture.withdrawals
    }

    /// The withdrawal row that was tapped. Live: only that very row, nil once it is no longer in the read list; no
    /// other row stands in. Samples keep their fallback for the review pictures.
    func pickedWithdrawal() -> L14Withdrawal? {
        if let liveWithdrawals {
            return liveWithdrawals.first { $0.id == pickedWithdrawID }
        }
        if live != nil { return nil }
        let all = L14Fixture.withdrawals + L14Fixture.olderWithdrawals
        return all.first { $0.id == pickedWithdrawID } ?? L14Fixture.withdrawals.first
    }

    func withdrawStatus(_ status: Int) -> (CheinCopy, L14Tone) {
        switch status {
        case 1: return (L14Copy.withdrawOK, .ok)
        case 2: return (L14Copy.withdrawFail, .err)
        case 3: return (L14Copy.withdrawStatusUnknown, .mute)
        default: return (L14Copy.withdrawing, .warn)
        }
    }

    func withdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {
        if live != nil { return Self.liveWithdrawStages(status) }
        let past = status == 1 || status == 2
        let last = status == 2 ? L14Copy.returnedBalance : L14Copy.credited
        return [
            (L14Copy.stageRequest, true),
            (L14Copy.stageReview, true),
            (L14Copy.stepOffline, past),
            (last, past)
        ]
    }

    /// Live stages mark only what the server's status proves (`ums_member_withdrawal.status`). 处理中 covers both
    /// 0 待审核 and 1 审核通过, so 平台审核 is not marked done; 2 审核失败 returns the balance at review, without any
    /// offline payout; 状态待确认 proves nothing past the request.
    static func liveWithdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {
        let paid: Bool = status == 1
        let refused: Bool = status == 2
        let last: CheinCopy = refused ? L14Copy.returnedBalance : L14Copy.credited
        return [
            (L14Copy.stageRequest, true),
            (L14Copy.stageReview, paid || refused),
            (L14Copy.stepOffline, paid),
            (last, paid || refused)
        ]
    }

    func serial(for id: String) -> String {
        if live != nil { return id }
        return "TX\(id.uppercased())20261208"
    }

    func loadOlderWithdrawals() {
        guard !showOlderWithdrawals, !loadingOlderWithdrawals else { return }
        if live != nil { liveMoreWithdrawals(); return }
        loadingOlderWithdrawals = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self.showOlderWithdrawals = true
            self.loadingOlderWithdrawals = false
            self.chime(.selection)
        }
    }

    func invoiceStatus(_ key: String) -> CheinCopy {
        switch key {
        case "paused": return L14Copy.refundCheck
        case "issued": return L14Copy.issued
        case "rejected": return L14Copy.rejected
        case "cancelled": return L14Copy.withdrawn
        default: return L14Copy.issuing
        }
    }

    func invoiceTone(_ key: String) -> L14Tone {
        switch key {
        case "issued": return .ok
        case "rejected": return .err
        case "cancelled": return .mute
        default: return .warn
        }
    }
}
