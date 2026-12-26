import CheinDesign
import Foundation

public enum L13Tone: Sendable {
    case ok
    case warn
    case info
    case mute
    case err
}

public enum L13OrderStatus: String, Sendable {
    case pendingPayment = "pending_payment"
    case notStarted = "not_started"
    case inProgress = "in_progress"
    case completed
    case refunding
    case refunded
    case cancelled
    case nonRefundable = "non_refundable"
    case manualRefund = "manual_refund"
    /// Live only: the order read came back with a state the app cannot place. It is never called 进行中 and
    /// offers no write; a later read shows the server's state.
    case unknown

    var text: CheinCopy {
        switch self {
        case .pendingPayment: L13Copy.awaitingPayment
        case .notStarted: L13Copy.notStarted
        case .inProgress: L13Copy.inProgress
        case .completed: L13Copy.completed
        case .refunding: L13Copy.refunding
        case .refunded: L13Copy.refunded
        case .cancelled: L13Copy.cancelled
        case .nonRefundable: L13Copy.nonRefundable
        case .manualRefund: L13Copy.manual
        case .unknown: L13Copy.statusUnknown
        }
    }

    var headline: CheinCopy {
        switch self {
        case .pendingPayment: CheinCopy(zh: "还没付款", en: "Not paid yet")
        case .notStarted: CheinCopy(zh: "还没开场", en: "Not started yet")
        case .inProgress: CheinCopy(zh: "正在进行", en: "In progress")
        case .completed: CheinCopy(zh: "已经完成", en: "Already completed")
        case .refunding: L13Copy.submitted
        case .refunded: L13Copy.refunded
        case .cancelled: L13Copy.orderCancelled
        case .nonRefundable: L13Copy.nonRefundable
        case .manualRefund: CheinCopy(zh: "售后处理进度", en: "After-sales progress")
        case .unknown: L13Copy.statusUnknown
        }
    }

    var detail: CheinCopy {
        switch self {
        case .pendingPayment:
            CheinCopy(zh: "请在 15 分钟内完成支付，超时订单将自动关闭", en: "Please pay within 15 minutes. Unpaid orders close automatically")
        case .notStarted:
            CheinCopy(zh: "开场前在票夹出示入场码即可入场", en: "Show your entry code in the ticket wallet before start to enter")
        case .inProgress:
            CheinCopy(zh: "已首次扫码，祝你玩得开心", en: "First scan done; have fun")
        case .completed:
            CheinCopy(zh: "感谢参与，图鉴与通关奖励已发放", en: "Thanks for taking part; your collection and clear rewards have been issued")
        case .refunding:
            CheinCopy(zh: "平台审核通过后原路退回，预计 1–3 个工作日到账", en: "Refunded to the original payment method after approval, expected within 1–3 business days")
        case .refunded:
            CheinCopy(zh: "现金已原路退回微信，积分已返还到账户", en: "Cash was refunded to WeChat, and points were returned to your account")
        case .cancelled:
            CheinCopy(zh: "名额已释放，需要时请重新报名", en: "Spot released. Sign up again if needed.")
        case .nonRefundable:
            CheinCopy(zh: "已过退款截止时间（开场前 24 小时），如有问题请联系客服", en: "Past the refund deadline (24 hours before start); contact Support if you have questions")
        case .manualRefund:
            CheinCopy(zh: "客服正在核对，处理结果会通过站内消息通知你", en: "Support is checking; you'll be notified of the outcome via in-app message")
        case .unknown:
            L13Copy.statusUnknownLine
        }
    }

    var tone: L13Tone {
        switch self {
        case .pendingPayment, .refunding: .warn
        case .notStarted: .info
        case .inProgress, .completed: .ok
        case .refunded, .cancelled, .nonRefundable, .manualRefund, .unknown: .mute
        }
    }
}

/// 发票 on the order detail (`zzz-r2-1219f.js` order-detail `inv`): 未申请 / 开具中 / 已开具 / 退款核对中 / 暂不可申请.
public enum L13InvoiceStatus: String, Sendable {
    case can
    case issuing
    case issued
    case paused
    /// The organiser has no invoicing entity yet (开票单位开通后可申请).
    case blocked
}

public struct L13Order: Identifiable, Sendable {
    public let id: String
    let title: CheinCopy
    let mode: CheinCopy
    let modeTone: L13Tone
    let when: CheinCopy
    let address: CheinCopy?
    var status: L13OrderStatus
    let price: Double
    let qty: Int
    let points: Int
    let pointYuan: Double
    let number: String
    let ticket: CheinCopy
    let org: CheinCopy
    let team: Bool
    let free: Bool
    var reason: CheinCopy?
    /// Live only: the payment transaction id from the order read (nil in samples and when absent).
    var transactionID: String?
    /// Live only: the order can be refunded right now (`refundable`, paid, not scanned). Nil in samples.
    var canRefund: Bool?
    /// Live only: server display facts for the detail page. Nil in samples (the prototype lines show).
    var facts: L13OrderFacts?
    /// Live only: the server's payment method label (`paymentTypeLabel`). Nil hides the row.
    var paymentLabel: String?
    /// Live only: the activity / topic cover (https). Nil in samples, which keep the bundled picture.
    var coverURL: String?
    /// Live only: the server's invoice status for this order. Nil derives it from the order status.
    public var invoice: L13InvoiceStatus?
    /// Live only: the server's invoice request for this order (`invoiceApplicationId`, digits), set together with
    /// `invoice`; 查看申请 opens it. Nil in samples and when the order has no request.
    public var invoiceApplicationID: String? = nil
    /// Live only: the issued invoice number (`invoiceNo`); nil hides the 发票号 row.
    public var invoiceNo: String? = nil
    /// QA-385: `activityId` or `topicId` of the play 查看记录 opens (as `L13Ticket.play`); empty when it opens none.
    /// Live it is set only for a registered, paid, completed explore order with an owner (`ProfileOrderRecordSection`).
    var play: [String: String]
    /// batch 28, live only: the registration whose 同行席位 opens journey-seats (paid, registered, more than one seat,
    /// as the old order detail's `seatsOpen`). Nil in samples and where the lobby cannot open.
    public var seatsRegistration: String?
    /// Live only: the organiser's club id from the order read (`club.id`); nil when the order names none. Sample nil.
    var clubID: String?
    /// Live only: the exact word where one state has several (可使用, 已结束, 活动已取消, 退款审核中). Nil: the state's own.
    var statusTag: CheinCopy?

    public init(id: String, title: CheinCopy, mode: CheinCopy, modeTone: L13Tone, when: CheinCopy, address: CheinCopy?,
                status: L13OrderStatus, price: Double, qty: Int, points: Int, pointYuan: Double, number: String,
                ticket: CheinCopy, org: CheinCopy, team: Bool, free: Bool, reason: CheinCopy?,
                transactionID: String? = nil, canRefund: Bool? = nil, facts: L13OrderFacts? = nil,
                paymentLabel: String? = nil, coverURL: String? = nil, invoice: L13InvoiceStatus? = nil,
                play: [String: String] = [:], clubID: String? = nil, statusTag: CheinCopy? = nil) {
        self.statusTag = statusTag
        self.id = id; self.title = title; self.mode = mode; self.modeTone = modeTone; self.when = when
        self.address = address; self.status = status; self.price = price; self.qty = qty; self.points = points
        self.pointYuan = pointYuan; self.number = number; self.ticket = ticket; self.org = org; self.team = team
        self.free = free; self.reason = reason; self.transactionID = transactionID; self.canRefund = canRefund
        self.facts = facts; self.paymentLabel = paymentLabel; self.coverURL = coverURL; self.invoice = invoice
        self.play = play; self.clubID = clubID
    }

    var statusText: CheinCopy { statusTag ?? status.text }
    var gross: Double { price * Double(qty) }
    var wechat: Double { gross - pointYuan }
    var family: Bool { ticket.zh.contains("亲子") }
    var explore: Bool { mode.zh == "自由探索" }

    /// The time line under the title. A play without fixed dates says until when it can be played, and only while the
    /// ticket can still be used; with neither there is no line, never a dash.
    var timeLine: CheinCopy {
        guard when.zh.isEmpty else { return when }
        guard status == .notStarted || status == .inProgress,
              let day = L13PageDate.isoDay(facts?.validUntil) else { return when }
        return CheinCopy(zh: "\(L13Copy.playUntil.zh) \(day.zh)", en: "\(L13Copy.playUntil.en)\(day.en)")
    }
}

/// Display text from the live order read (already formatted by the app). Missing values stay nil and show a dash.
public struct L13OrderFacts: Sendable {
    var paidAt: String?
    var registrant: String?
    /// Server-masked; never unmasked locally.
    var phone: String?
    var signupDate: String?
    var redeemedAt: String?
    var validUntil: String?
    /// The server's refund window line (`refundDeadlineDisplay`), e.g. "可免费取消至 2026-12-11 19:30". Nil hides it.
    var refundDeadline: String?
    /// The server's `firstSuccessfulScanAt`, only when it is a real moment; nil: there was no scan (QA-584: a pass
    /// started with one tap has none).
    var firstScanAt: String?
    /// QA-584: a self-play pass started with one tap (server `playStartedAt`, no scan). The timeline shows the started
    /// step without a time; nothing about money reads it.
    var playStarted: Bool

    public init(paidAt: String?, registrant: String?, phone: String?, signupDate: String?, redeemedAt: String?, validUntil: String?,
                refundDeadline: String? = nil, playStarted: Bool = false, firstScanAt: String? = nil) {
        self.paidAt = paidAt; self.registrant = registrant; self.phone = phone
        self.signupDate = signupDate; self.redeemedAt = redeemedAt; self.validUntil = validUntil
        self.refundDeadline = refundDeadline
        self.firstScanAt = firstScanAt
        self.playStarted = playStarted
    }
}

public struct L13TeamRef: Sendable {
    let title: CheinCopy
    /// `joinedCount/maxMembers`; empty when the server sent either as null (no value is drawn).
    let count: String
    /// Live only: the team's id from `/api/team/my`; team-detail opens it. Nil in samples.
    let teamID: String?

    public init(title: CheinCopy, count: String, teamID: String? = nil) {
        self.title = title
        self.count = count
        self.teamID = teamID
    }
}

public struct L13Ticket: Identifiable, Sendable {
    public let id: String
    let title: CheinCopy
    let subtitle: CheinCopy
    var tag: CheinCopy?
    let expiry: CheinCopy?
    let tone: L13Tone
    let team: L13TeamRef?
    let orderID: String
    var locked: Bool
    var completed: Bool
    let noGame: Bool
    /// `activityId` or `topicId` of the play this registration opens; empty when it opens none.
    let play: [String: String]
    /// The event this ticket is for, in digits (`play` is empty until its play opens); nil for a theme.
    let eventID: String?
    /// The route this ticket is for, in digits; nil for an event.
    let topicID: String?
    /// Live seats only: the seat's https cover (tickets take their order's).
    let coverURL: String?
    /// A claimed companion seat (`L13CompanionSeat`): no order, no entry code, no refund, no team.
    public let seat: Bool

    public init(id: String, title: CheinCopy, subtitle: CheinCopy, tag: CheinCopy?, expiry: CheinCopy?, tone: L13Tone,
                team: L13TeamRef?, orderID: String, locked: Bool, completed: Bool, noGame: Bool, play: [String: String] = [:],
                coverURL: String? = nil, seat: Bool = false, eventID: String? = nil, topicID: String? = nil) {
        self.eventID = eventID; self.topicID = topicID
        self.id = id; self.title = title; self.subtitle = subtitle; self.tag = tag; self.expiry = expiry
        self.tone = tone; self.team = team; self.orderID = orderID; self.locked = locked
        self.completed = completed; self.noGame = noGame; self.play = play
        self.coverURL = coverURL; self.seat = seat
    }
}

public enum L13CouponState: Int, Sendable {
    case ready = 0
    case used = 1
    case expired = 2
    case voided = 3
}

public struct L13Coupon: Identifiable, Sendable {
    public let id: String
    let name: CheinCopy
    let status: L13CouponState
    let notStarted: Bool
    let detail: CheinCopy
    let shop: CheinCopy?
    let date: CheinCopy
    let merchant: CheinCopy
    let used: CheinCopy?
    /// 券号 on the code card; nil hides the fact.
    let number: String?

    public init(id: String, name: CheinCopy, status: L13CouponState, notStarted: Bool, detail: CheinCopy,
                shop: CheinCopy?, date: CheinCopy, merchant: CheinCopy, used: CheinCopy?, number: String? = nil) {
        self.id = id; self.name = name; self.status = status; self.notStarted = notStarted; self.detail = detail
        self.shop = shop; self.date = date; self.merchant = merchant; self.used = used; self.number = number
    }

    var label: CheinCopy {
        if notStarted { return L13Copy.notStarted }
        switch status {
        case .ready: return L13Copy.ready
        case .used: return L13Copy.used
        case .expired: return L13Copy.expired
        case .voided: return L13Copy.voided
        }
    }

    var tone: L13Tone {
        if notStarted { return .info }
        switch status {
        case .ready: return .ok
        case .used: return .mute
        case .expired, .voided: return .err
        }
    }

    var screenState: String {
        if notStarted { return "not-started" }
        switch status {
        case .ready: return "normal"
        case .used: return "used"
        case .expired: return "expired"
        case .voided: return "unavailable"
        }
    }
}

enum L13Money {
    static func exact(_ value: Double) -> String {
        String(format: "¥%.2f", value)
    }

    static func compact(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.001 {
            return "¥\(Int(value.rounded()))"
        }
        return exact(value)
    }

    /// The server's order `currency` (ISO 4217); nil, empty or CNY is ¥ as before. USD reads US$; any other code
    /// is written before the figure, so an amount never shows a currency it is not in.
    static func symbol(_ currency: String?) -> String {
        let code: String = (currency ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if code.isEmpty || code == "CNY" || code == "RMB" { return "¥" }
        if code == "USD" { return "US$" }
        return code + " "
    }

    static func exact(_ value: Double, currency: String?) -> String {
        let figure: String = String(format: "%.2f", value)
        return symbol(currency) + figure
    }

    static func compact(_ value: Double, currency: String?) -> String {
        if abs(value.rounded() - value) < 0.001 {
            let whole: Int = Int(value.rounded())
            return symbol(currency) + "\(whole)"
        }
        return exact(value, currency: currency)
    }
}

enum L13Fixtures {
    static let orders: [L13Order] = [
        L13Order(id: "o1", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "12.12 19:30 – 21:30", en: "12.12 19:30 – 21:30"), address: CheinCopy(zh: "外滩老码头 · 中山东二路 22 号", en: "Bund Old Dock · 22 Zhongshan East 2nd Road"), status: .notStarted, price: 68, qty: 2, points: 1000, pointYuan: 10, number: "CY202612101930120", ticket: CheinCopy(zh: "成人票", en: "Adult ticket"), org: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), team: true, free: false, reason: nil),
        L13Order(id: "o2", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), mode: CheinCopy(zh: "自由探索", en: "Free Explore"), modeTone: .ok, when: CheinCopy(zh: "12.14 10:00 – 12.26 23:59", en: "12.14 10:00 – 12.26 23:59"), address: nil, status: .pendingPayment, price: 39, qty: 1, points: 0, pointYuan: 0, number: "CY202612110812551", ticket: CheinCopy(zh: "单人票", en: "Single ticket"), org: CheinCopy(zh: "城瘾官方", en: "Chein Official"), team: false, free: false, reason: nil),
        L13Order(id: "o3", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "12.09 09:00 – 01.09 23:59", en: "12.09 09:00 – 01.09 23:59"), address: CheinCopy(zh: "苏州河 · 四行仓库", en: "Suzhou Creek · Sihang Warehouse"), status: .inProgress, price: 49, qty: 2, points: 0, pointYuan: 0, number: "CY202612090911032", ticket: CheinCopy(zh: "亲子票（1 大 1 小）", en: "Family ticket (1 adult, 1 child)"), org: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), team: false, free: false, reason: nil),
        L13Order(id: "o4", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "12.20 14:00 – 18:00", en: "12.20 14:00 – 18:00"), address: CheinCopy(zh: "浦东 · 世纪大道 100 号", en: "Pudong · 100 Century Avenue"), status: .refunding, price: 59, qty: 1, points: 0, pointYuan: 0, number: "CY202611211402118", ticket: CheinCopy(zh: "成人票", en: "Adult ticket"), org: CheinCopy(zh: "城瘾官方", en: "Chein Official"), team: false, free: false, reason: L13Copy.reasonPlans),
        L13Order(id: "o5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "12.02 13:00 – 16:00", en: "12.02 13:00 – 16:00"), address: CheinCopy(zh: "徐汇 · 武康路 393 号", en: "Xuhui · 393 Wukang Road"), status: .completed, price: 39, qty: 1, points: 0, pointYuan: 0, number: "CY202612021300087", ticket: CheinCopy(zh: "成人票", en: "Adult ticket"), org: CheinCopy(zh: "城瘾官方", en: "Chein Official"), team: false, free: false, reason: nil),
        L13Order(id: "o6", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), mode: CheinCopy(zh: "自由探索", en: "Free Explore"), modeTone: .ok, when: CheinCopy(zh: "11.18 10:00 – 11.30 23:59", en: "11.18 10:00 – 11.30 23:59"), address: nil, status: .refunded, price: 29, qty: 1, points: 300, pointYuan: 3, number: "CY202611181000776", ticket: CheinCopy(zh: "单人票", en: "Single ticket"), org: CheinCopy(zh: "城瘾官方", en: "Chein Official"), team: false, free: false, reason: L13Copy.reasonWrong),
        L13Order(id: "o7", title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), mode: CheinCopy(zh: "活动", en: "Event"), modeTone: .mute, when: CheinCopy(zh: "12.13 14:00 – 16:00", en: "12.13 14:00 – 16:00"), address: CheinCopy(zh: "武康路 · 武康大楼", en: "Wukang Road · Wukang Mansion"), status: .notStarted, price: 0, qty: 1, points: 0, pointYuan: 0, number: "CY202612081400213", ticket: CheinCopy(zh: "免费票", en: "Free ticket"), org: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), team: false, free: true, reason: nil),
        L13Order(id: "o8", title: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "12.20 10:00 – 12:30", en: "12.20 10:00 – 12:30"), address: CheinCopy(zh: "豫园 · 九曲桥", en: "Yu Garden · Nine-Turn Bridge"), status: .nonRefundable, price: 88, qty: 1, points: 0, pointYuan: 0, number: "CY202612051000654", ticket: CheinCopy(zh: "成人票", en: "Adult ticket"), org: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), team: false, free: false, reason: nil),
        L13Order(id: "o9", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), mode: CheinCopy(zh: "城市定向", en: "City Orienteering"), modeTone: .warn, when: CheinCopy(zh: "11.28 19:30 – 21:30", en: "11.28 19:30 – 21:30"), address: CheinCopy(zh: "外滩老码头 · 中山东二路 22 号", en: "Bund Old Dock · 22 Zhongshan East 2nd Road"), status: .manualRefund, price: 68, qty: 1, points: 0, pointYuan: 0, number: "CY202611281930441", ticket: CheinCopy(zh: "成人票", en: "Adult ticket"), org: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), team: false, free: false, reason: nil)
    ]

    static let tickets: [L13Ticket] = [
        L13Ticket(id: "w1", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), subtitle: CheinCopy(zh: "今晚 19:30 · 外滩老码头", en: "Tonight 19:30 · Bund Old Dock"), tag: nil, expiry: CheinCopy(zh: "今天 23:59 前有效", en: "Today, 23:59"), tone: .warn, team: L13TeamRef(title: CheinCopy(zh: "外滩夜行小队", en: "Bund Night Walk crew"), count: "3/6"), orderID: "o1", locked: false, completed: false, noGame: false),
        L13Ticket(id: "w2", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), subtitle: CheinCopy(zh: "自由探索 · 剩 12 天 · 已核销 2/5 家", en: "Free Explore · 12 days left · 2/5 shops redeemed"), tag: nil, expiry: CheinCopy(zh: "12 天内过期", en: "Expires in 12 days"), tone: .ok, team: nil, orderID: "o2", locked: false, completed: false, noGame: false),
        L13Ticket(id: "w3", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), subtitle: CheinCopy(zh: "城市定向 · 剩 30 天 · 1 大 1 小同享", en: "City Orienteering · 30 days left · 1 adult 1 child shared"), tag: CheinCopy(zh: "未通关", en: "Not cleared"), expiry: CheinCopy(zh: "30 天内过期", en: "Expires in 30 days"), tone: .warn, team: L13TeamRef(title: CheinCopy(zh: "胶片二人组", en: "Film duo"), count: "2/4"), orderID: "o3", locked: false, completed: false, noGame: false),
        L13Ticket(id: "w4", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), subtitle: CheinCopy(zh: "城市定向 · 剩 45 天", en: "City Orienteering · 45 days left"), tag: CheinCopy(zh: "已通关", en: "Cleared"), expiry: nil, tone: .warn, team: nil, orderID: "o5", locked: false, completed: true, noGame: false),
        L13Ticket(id: "w5", title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), subtitle: CheinCopy(zh: "同伴席位 · 剩 3 天 · 阿柚 赠送", en: "Companion seat · 3 days left · Gift from Ayou"), tag: nil, expiry: CheinCopy(zh: "3 天内过期", en: "Expires in 3 days"), tone: .info, team: nil, orderID: "o7", locked: false, completed: false, noGame: true),
        L13Ticket(id: "w6", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), subtitle: CheinCopy(zh: "城市定向", en: "City Orienteering"), tag: L13Copy.refunding, expiry: nil, tone: .warn, team: nil, orderID: "o4", locked: true, completed: false, noGame: false),
        L13Ticket(id: "w7", title: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), subtitle: CheinCopy(zh: "场次", en: "Sessions"), tag: CheinCopy(zh: "12月20日开始", en: "Starts Dec 20"), expiry: nil, tone: .warn, team: nil, orderID: "o8", locked: true, completed: false, noGame: false)
    ]

    static let coupons: [L13Coupon] = [
        L13Coupon(id: "q1", name: CheinCopy(zh: "到店立减10元", en: "10 off when you visit"), status: .ready, notStarted: false, detail: CheinCopy(zh: "满 50 元可用 · 限堂食，不与其他优惠同享", en: "Min. spend ¥50 · Dine-in only, can’t be combined with other offers"), shop: CheinCopy(zh: "老码头咖啡 · 中山东二路 579 号", en: "Old Dock Coffee · 579 Zhongshan East 2nd Road"), date: CheinCopy(zh: "有效期至 12月31日", en: "Valid until Dec 31"), merchant: CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee"), used: nil, number: "CQ-Q1-0921"),
        L13Coupon(id: "q2", name: CheinCopy(zh: "第二杯半价", en: "Second cup half price"), status: .ready, notStarted: true, detail: CheinCopy(zh: "任意饮品第二杯半价", en: "Second drink of any kind half price"), shop: CheinCopy(zh: "苏州河胶片咖啡 · 光复路 1 号", en: "Suzhou Creek Film Cafe · 1 Guangfu Road"), date: CheinCopy(zh: "12月15日 10:00 · 有效期至 1月15日", en: "Dec 15, 10:00 · valid until Jan 15"), merchant: CheinCopy(zh: "苏州河胶片咖啡", en: "Suzhou Creek Film Cafe"), used: nil),
        L13Coupon(id: "q3", name: CheinCopy(zh: "免费观景票", en: "Free viewing ticket"), status: .used, notStarted: false, detail: CheinCopy(zh: "外白渡桥观景台单人票一张", en: "One solo ticket to Waibaidu Bridge viewing deck"), shop: CheinCopy(zh: "外白渡桥观景台 · 黄浦路 2 号", en: "Waibaidu Bridge viewing deck · 2 Huangpu Road"), date: CheinCopy(zh: "有效期至 12月20日", en: "Valid until Dec 20"), merchant: CheinCopy(zh: "外白渡桥观景台", en: "Waibaidu Bridge viewing deck"), used: CheinCopy(zh: "12月9日 20:41 已核销", en: "Redeemed Dec 9, 20:41")),
        L13Coupon(id: "q4", name: CheinCopy(zh: "外滩夜行 8 折券", en: "Bund Night Walk 20% off coupon"), status: .expired, notStarted: false, detail: CheinCopy(zh: "报名外滩夜行任意场次可用", en: "Sign up for any Bund Night Walk session"), shop: nil, date: CheinCopy(zh: "有效期至 12月1日", en: "Valid until Dec 1"), merchant: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), used: nil),
        L13Coupon(id: "q5", name: CheinCopy(zh: "胶片冲洗 9 折", en: "10% off film developing"), status: .voided, notStarted: false, detail: CheinCopy(zh: "彩色负片冲扫", en: "Color negative film processing and scanning"), shop: CheinCopy(zh: "暗房 35 · 长乐路 88 号", en: "Darkroom 35 · 88 Changle Road"), date: CheinCopy(zh: "该券已被平台手动失效", en: "This coupon was voided by the platform"), merchant: CheinCopy(zh: "暗房 35", en: "Darkroom 35"), used: nil)
    ]

    static let reasons: [CheinCopy] = [
        L13Copy.reasonPlans, L13Copy.reasonWrong, L13Copy.reasonWeather,
        L13Copy.reasonCompanion, L13Copy.reasonExpect, L13Copy.reasonOther
    ]

    static let stamps: [(CheinCopy, Bool)] = [
        (L13Copy.dockCoffee, true), (L13Copy.gardenBridge, true), (L13Copy.peaceHotel, true),
        (L13Copy.grandTheatre, true), (L13Copy.bookstore, false), (L13Copy.yifeng, false)
    ]

    static func order(_ id: String, in orders: [L13Order]) -> L13Order {
        // Live lists can be empty (still loading, or a deep link); the page shows its loading state then.
        orders.first { $0.id == id } ?? orders.first ?? Self.orders[0]
    }

    static func ticket(_ id: String) -> L13Ticket {
        tickets.first { $0.id == id } ?? tickets[0]
    }

    static func coupon(_ id: String) -> L13Coupon {
        coupons.first { $0.id == id } ?? coupons[0]
    }

    static func status(for state: String, order: L13Order) -> L13OrderStatus {
        switch state {
        case "pending", "paying": return .pendingPayment
        case "in-progress": return .inProgress
        case "done", "expired", "wallet-expired": return .completed
        case "refunding": return .refunding
        case "refunded": return .refunded
        case "closed": return .cancelled
        case "non-refundable": return .nonRefundable
        case "manual": return .manualRefund
        default: return order.status
        }
    }

    /// `STATE_ORDER` (zzz-r2-1219f.js order-detail): the sample order a state opens on when no order is pushed.
    /// Only the states added with their own sample; the older states keep the current sample.
    static func sampleOrderID(for state: String) -> String? {
        switch state {
        case "paying": return "o2"
        case "free": return "o7"
        case "wallet-expired": return "o5"
        default: return nil
        }
    }

    /// `createdOf(o, plus)`: the sample order time read from the order number (CY yyyyMMddHHmm…), `plus` minutes.
    static func createdOf(_ order: L13Order, plus: Int = 0) -> CheinCopy {
        let digits = Array(order.number.dropFirst(2))
        guard order.number.hasPrefix("CY"), digits.count >= 12, digits.prefix(12).allSatisfy(\.isNumber) else {
            return CheinCopy(zh: "12月10日 19:00", en: "Dec 10, 19:00")
        }
        func number(_ from: Int, _ to: Int) -> Int { Int(String(digits[from..<to])) ?? 0 }
        let month = number(4, 6), day = number(6, 8), hour = String(digits[8..<10])
        let minute = String(format: "%02d", number(10, 12) + plus)
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let monthName = (1...12).contains(month) ? months[month - 1] : "\(month)"
        return CheinCopy(zh: "\(month)月\(day)日 \(hour):\(minute)", en: "\(monthName) \(day), \(hour):\(minute)")
    }

    static func transaction(for id: String) -> String {
        "4200002613202612\(id.dropFirst())7781"
    }

    static func refund(order: L13Order, qty: Int) -> (gross: Double, points: Int, cash: Double) {
        let gross = order.price * Double(qty)
        let points = order.qty == 0 ? 0 : Int((Double(order.points) * Double(qty) / Double(order.qty)).rounded())
        let pointYuan = order.qty == 0 ? 0 : (order.pointYuan * Double(qty) / Double(order.qty) * 100).rounded() / 100
        return (gross, points, gross - pointYuan)
    }
}

extension L13Order {
    /// QA-245 (MP scene-member-order-detail wxml:72 `wx:if="{{info.ticketName}}"`): the 票种 line only when the order
    /// names its ticket type; an unnamed one hides the row instead of showing 「— × 1」.
    func ticketTypeLine(_ lang: CheinLang) -> String? {
        let name = ticket.text(lang).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != "—" else { return nil }
        return L13Copy.times(qty, name).text(lang)
    }
}
