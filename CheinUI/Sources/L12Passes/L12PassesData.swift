import CheinRoute
import CheinDesign
import CheinAssets
import Foundation
import SwiftUI

// Live data for the passes lane (market, pass detail, pass order, membership, theme library, gift / redeem code,
// pass reveal, my participation list and detail). The app registers `L12PassesData` at launch; previews, CheinHost
// and tests resolve nil and keep the lane's sample data (`L12Data`).
//
// Values are display-ready strings from the server (they are shown verbatim in both languages). Unknown numbers stay
// nil; a page never shows 0 for a value it could not read.

/// One product on sale (`GET /api/marketing/product/list`, `GET /api/marketing/product/{id}`).
public struct L12LiveProduct: Sendable, Hashable {
    public let id: String
    public let kind: String
    public let city: String
    public let name: String
    public let validity: String
    /// "4 人" style seat line, nil for a one-person product.
    public let seats: String?
    /// "¥99.00"; nil when the product has no cash price.
    public let price: String?
    public let points: Int?
    public let topics: [String]
    /// Topic ids in the same order as `topics` (may be shorter when the server leaves some out).
    public let topicIDs: [String]
    public let canGift: Bool
    public let giftOnly: Bool

    public init(id: String, kind: String, city: String, name: String, validity: String, seats: String?, price: String?,
                points: Int?, topics: [String], topicIDs: [String], canGift: Bool, giftOnly: Bool) {
        self.id = id
        self.kind = kind
        self.city = city
        self.name = name
        self.validity = validity
        self.seats = seats
        self.price = price
        self.points = points
        self.topics = topics
        self.topicIDs = topicIDs
        self.canGift = canGift
        self.giftOnly = giftOnly
    }
}

/// One row in the market's 订单 tab.
public struct L12LiveOrder: Sendable, Hashable {
    /// Order number. Only a pass (platform membership) order opens `market-pass-order`.
    public let orderNo: String
    public let name: String
    public let status: String
    public let amount: String
    public let date: String
    public let opensPassOrder: Bool

    public init(orderNo: String, name: String, status: String, amount: String, date: String, opensPassOrder: Bool) {
        self.orderNo = orderNo
        self.name = name
        self.status = status
        self.amount = amount
        self.date = date
        self.opensPassOrder = opensPassOrder
    }
}

/// One gift row (bought for a friend, or received).
public struct L12LiveGift: Sendable, Hashable {
    public let id: String
    public let name: String
    public let status: String
    public let date: String

    public init(id: String, name: String, status: String, date: String) {
        self.id = id
        self.name = name
        self.status = status
        self.date = date
    }
}

/// `market` (通行证): one snapshot of the market page.
public struct L12LiveMarket: Sendable {
    public let signedIn: Bool
    /// Whole point balance; nil when unread (signed out, merchant, read failed).
    public let points: Int?
    /// True while the viewer holds an active platform pass.
    public let memberActive: Bool
    /// Server line for the member card ("剩 18 天" style); nil keeps the lane's copy.
    public let memberLine: String?
    /// Products are listed only while purchases are on (owner 2026-12-01: v1 without IAP).
    public let purchasesEnabled: Bool
    public let products: [L12LiveProduct]
    public let orders: [L12LiveOrder]
    public let giftsSent: [L12LiveGift]
    public let giftsReceived: [L12LiveGift]
    public let redeemEnabled: Bool

    public init(signedIn: Bool, points: Int?, memberActive: Bool, memberLine: String?, purchasesEnabled: Bool,
                products: [L12LiveProduct], orders: [L12LiveOrder], giftsSent: [L12LiveGift], giftsReceived: [L12LiveGift],
                redeemEnabled: Bool) {
        self.signedIn = signedIn
        self.points = points
        self.memberActive = memberActive
        self.memberLine = memberLine
        self.purchasesEnabled = purchasesEnabled
        self.products = products
        self.orders = orders
        self.giftsSent = giftsSent
        self.giftsReceived = giftsReceived
        self.redeemEnabled = redeemEnabled
    }
}

/// How the pass detail's pay bar may act.
public enum L12LiveBuy: Sendable, Hashable {
    /// Purchases are off in this release: the offer is shown read only with one calm line.
    case purchasesOff
    /// A guest: 购买 asks to sign in.
    case signIn
    /// Not for sale; the reason is a server sentence when there is one.
    case unavailable(reason: String?)
}

/// `market-pass` (通行证详情).
public struct L12LivePassDetail: Sendable {
    public let product: L12LiveProduct
    public let buy: L12LiveBuy

    public init(product: L12LiveProduct, buy: L12LiveBuy) {
        self.product = product
        self.buy = buy
    }
}

/// `market-pass-order` (通行证订单): one platform pass order, read only.
public struct L12LivePassOrder: Sendable {
    public let orderNo: String
    public let name: String
    public let sub: String
    /// The page state that matches the order: normal, pending, refunding, refunded, refund-rejected.
    public let pageState: String
    public let stateText: String
    public let refundText: String?
    public let refundAmount: String?
    public let refundTime: String?
    public let rejectReason: String?
    public let amount: String
    public let paidAt: String?
    public let validTo: String?

    public init(orderNo: String, name: String, sub: String, pageState: String, stateText: String, refundText: String?,
                refundAmount: String?, refundTime: String?, rejectReason: String?, amount: String, paidAt: String?,
                validTo: String?) {
        self.orderNo = orderNo
        self.name = name
        self.sub = sub
        self.pageState = pageState
        self.stateText = stateText
        self.refundText = refundText
        self.refundAmount = refundAmount
        self.refundTime = refundTime
        self.rejectReason = rejectReason
        self.amount = amount
        self.paidAt = paidAt
        self.validTo = validTo
    }
}

/// One plan on the membership page.
public struct L12LivePlan: Sendable, Hashable {
    /// "MONTH" / "YEAR" or the server's plan code.
    public let code: String
    public let title: String
    public let price: String
    public let validDays: Int?

    public init(code: String, title: String, price: String, validDays: Int?) {
        self.code = code
        self.title = title
        self.price = price
        self.validDays = validDays
    }
}

/// `market-membership` (城瘾30天通行证) and `pass-reveal`.
public struct L12LiveMembership: Sendable {
    /// normal, active, not-open or merchant.
    public let pageState: String
    public let active: Bool
    public let validTo: String?
    public let daysTotal: Int?
    public let daysRemaining: Int?
    public let libraryCount: Int?
    public let plans: [L12LivePlan]
    public let purchasesEnabled: Bool
    /// US App Store: the page shows the Apple part (`L12PassShop`).
    public let soldThroughApple: Bool

    public init(pageState: String, active: Bool, validTo: String?, daysTotal: Int?, daysRemaining: Int?,
                libraryCount: Int?, plans: [L12LivePlan], purchasesEnabled: Bool, soldThroughApple: Bool = false) {
        self.pageState = pageState
        self.active = active
        self.validTo = validTo
        self.daysTotal = daysTotal
        self.daysRemaining = daysRemaining
        self.libraryCount = libraryCount
        self.plans = plans
        self.purchasesEnabled = purchasesEnabled
        self.soldThroughApple = soldThroughApple
    }
}

/// One playable theme in `market-library`.
public struct L12LiveTheme: Sendable, Hashable {
    public let id: String
    public let title: String
    public let city: String
    /// 1 城市定向, 2 自由探索, 0 other.
    public let kind: Int
    public let free: Bool
    public let detail: String
    public let tags: [String]
    /// Remote cover URL; empty when the server has none.
    public let cover: String

    public init(id: String, title: String, city: String, kind: Int, free: Bool, detail: String, tags: [String], cover: String) {
        self.id = id
        self.title = title
        self.city = city
        self.kind = kind
        self.free = free
        self.detail = detail
        self.tags = tags
        self.cover = cover
    }
}

/// Result of a gift claim or a redeem-code write.
public enum L12LiveClaim: Sendable, Hashable {
    case claimed
    /// Done, with what the server's answer names (MP gift `goOrder`): the claimed gift's registration (`registrationId`,
    /// opens that order), or the one theme a code unlocked (`topicIds` with exactly one id, opens that theme). Nil keeps
    /// the page's general next step.
    case claimedOpening(registrationID: String?, topicID: String?)
    /// The gift link is missing or dead.
    case missing
    /// Refused; the reason is a display sentence when the server gave one.
    case failed(reason: String?)
    /// No answer: tap again with the same request id.
    case unknown
    /// A guest: the app asked for sign-in.
    case signIn
    /// The service is closed (redeem codes off, no configuration).
    case unavailable
}

/// One participation (我的参与) row and its detail.
public struct L12LiveRecord: Sendable, Hashable {
    /// Registration id.
    public let id: String
    /// Activity or topic id the record plays; empty when unknown.
    public let sourceID: String
    public let isTopic: Bool
    public let name: String
    /// Order state code: notStarted, passReady (a pass never played), inProgress, completed, passEnded, pendingPayment,
    /// playStarted (a pass started with one tap), cancelled, activityCancelled, expired, refunding, refundReview, refunded, manualRefund, nonRefundable, unknown. The lane words it in both languages.
    public let state: String
    /// "explore" (自由探索), "topic" (主题) or "activity" (活动).
    public let kind: String
    /// "MM.dd – MM.dd", or one day; empty when unknown.
    public let date: String
    public let address: String
    /// true 已核销, false 待核销, nil when there is no ticket to verify.
    public let verified: Bool?
    public let voucher: Bool
    /// Remote cover URL; empty when the server has none.
    public let cover: String
    public let canCancel: Bool
    /// 本次定向成绩 (MP participation-detail `scoreEntry`): the theme and activity ids of the score read, set only for the
    /// viewer's own city-orienteering record whose registration names both (`ParticipationOrientScoreEntry.request`).
    /// Empty hides the row. A topic record reads activity "0" (the self-play filter).
    public let scoreTopicID: String
    public let scoreActivityID: String

    public init(id: String, sourceID: String, isTopic: Bool, name: String, state: String, kind: String, date: String,
                address: String, verified: Bool?, voucher: Bool, cover: String, canCancel: Bool,
                scoreTopicID: String = "", scoreActivityID: String = "") {
        self.id = id
        self.sourceID = sourceID
        self.isTopic = isTopic
        self.name = name
        self.state = state
        self.kind = kind
        self.date = date
        self.address = address
        self.verified = verified
        self.voucher = voucher
        self.cover = cover
        self.canCancel = canCancel
        self.scoreTopicID = scoreTopicID
        self.scoreActivityID = scoreActivityID
    }

    /// Ids for `orient-score`, only when the record names both; nil hides 定向成绩.
    public var scoreParams: [String: String]? {
        guard !scoreTopicID.isEmpty, !scoreActivityID.isEmpty else { return nil }
        return ["topicId": scoreTopicID, "activityId": scoreActivityID]
    }

    /// The list tab: 1 未开始, 2 进行中, 3 已完成, 0 only under 全部.
    public var tab: Int {
        switch state {
        case "notStarted", "passReady": return 1
        case "inProgress", "playStarted": return 2
        case "completed", "passEnded": return 3
        default: return 0
        }
    }
}

@MainActor
public protocol L12PassesData: AnyObject {
    /// True when a member is signed in.
    var isSignedIn: Bool { get }
    /// Opens the app's deferred sign-in (the same sheet the old screens used).
    func requestSignIn()

    func market() async -> CheinLoad<L12LiveMarket>
    func passDetail(productID: String) async -> CheinLoad<L12LivePassDetail>
    func passOrder(orderNo: String) async -> CheinLoad<L12LivePassOrder>
    func membership() async -> CheinLoad<L12LiveMembership>
    /// kind: "all", "city" (城市定向), "free" (自由探索): the library tabs.
    func library(kind: String) async -> CheinLoad<[L12LiveTheme]>
    /// `POST /api/marketing/product/gifts/claim`; the request id is kept per token so a retry is idempotent.
    func claimGift(token: String) async -> L12LiveClaim
    /// Redeem codes are on for this viewer (guests may read it too).
    func redeemEnabled() async -> Bool
    func redeemCode(_ code: String) async -> L12LiveClaim

    /// Signed out reads `.failed` after asking for sign-in; pages show their signed-out state from `isSignedIn`.
    func participations() async -> CheinLoad<[L12LiveRecord]>
    func participation(id: String) async -> CheinLoad<L12LiveRecord>
    /// 我的角色卡 (MP participation-detail `_probeCharacter`): the theme id (digits) of this registration when the
    /// viewer's own role card for it exists (`GET api/play/character?topicId=`, created or with attributes); nil when
    /// the record has no theme, the card does not exist or the read failed. One call is one probe.
    func characterCardTopic(recordID: String) async -> String?
    /// The app's orienteering score page (MP `subpackageMember/orient-score/index?topicId=&activityId=`) for the ids a
    /// record carries (`L12LiveRecord.scoreParams`); nil where the app has none (previews, fixtures, tests).
    func orientScorePage(topicID: String, activityID: String) -> AnyView?

    /// The pass sold through Apple; nil where the app has none (fixtures).
    var passShop: L12PassShop? { get }
}

public extension L12PassesData {
    var passShop: L12PassShop? { nil }
    func characterCardTopic(recordID: String) async -> String? { nil }
    func orientScorePage(topicID: String, activityID: String) -> AnyView? { nil }
}

// MARK: - Mapping into the lane's display types

enum L12Live {
    @MainActor static var data: L12PassesData? {
        #if DEBUG
        // CheinHost pictures of the live participation pages (`L12LiveSample`); nil everywhere else.
        if let sample = L12LiveSample.data { return sample }
        #endif
        return CheinData.resolve(L12PassesData.self)
    }

    /// QA-218 OWNER RULE: iOS v1 sells no passes. The live pass detail shows 通行证暂未开放: no price, no 购买 or
    /// 登录后购买, and no product read, whatever the server answers.
    static let passesSoldOnIOS = false

    static func copy(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }

    /// A server refusal on a page: the Chinese page keeps the server's sentence only when it has Chinese characters,
    /// at most 80 of them, and names no "exception" or "error"; the English page always reads the lane's own line.
    static func reason(_ text: String?, fallback: CheinCopy) -> CheinCopy {
        let trimmed: String = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard isChineseSentence(trimmed) else { return fallback }
        return CheinCopy(zh: trimmed, en: fallback.en)
    }

    /// A server id as page params take it: plain positive digits, else nil.
    static func digits(_ raw: String?) -> String? {
        let text: String = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(text), value > 0, String(value) == text else { return nil }
        return text
    }

    static func isChineseSentence(_ text: String) -> Bool {
        guard !text.isEmpty, text.count <= 80 else { return false }
        let lower: String = text.lowercased()
        if lower.contains("exception") || lower.contains("error") { return false }
        return text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value)
        }
    }

    static func product(_ value: L12LiveProduct) -> L12Product {
        let priceText = value.price ?? (value.points.map { "\($0) 积分" } ?? "")
        let pointsCopy: CheinCopy? = value.points.map { CheinCopy(zh: "\($0) 积分", en: "\($0) points") }
        let topicCount = value.topics.count
        return L12Product(
            id: value.id,
            kind: copy(value.kind),
            city: copy(value.city),
            name: copy(value.name),
            validity: copy(value.validity),
            cover: max(1, topicCount),
            seats: value.seats.map(copy),
            seatsArePeople: value.seats != nil,
            price: priceText,
            points: value.points,
            topics: value.topics.map(copy),
            canGift: value.canGift,
            footer: CheinCopy(zh: "\(topicCount) 个主题可玩", en: "\(topicCount) themes playable"),
            place: copy(value.validity),
            pointsCopy: pointsCopy,
            payCopy: CheinCopy(zh: "支付 \(priceText)", en: "Pay \(priceText)"),
            shortPoints: nil,
            needCopy: nil,
            readyCopy: CheinCopy(zh: "\(topicCount) 个主题已可玩", en: "\(topicCount) themes ready")
        )
    }

    static func theme(_ value: L12LiveTheme) -> L12Theme {
        L12Theme(
            id: value.id,
            topicID: value.id,
            title: copy(value.title),
            city: copy(value.city),
            kind: value.kind,
            free: value.free,
            detail: copy(value.detail),
            tags: value.tags.map(copy),
            img: value.cover
        )
    }

    /// The same word as order-list and order-detail for the same order (`L13OrderStatus.text`, `L13LiveMap.statusTag`):
    /// MP mycanyu and the order pages share one read model (`summarizeOrderState`). An unknown code is never a done word.
    static func recordState(_ code: String) -> CheinCopy {
        switch code {
        case "notStarted": return L12Copy.notStarted
        case "passReady": return CheinCopy(zh: "可使用", en: "Ready to use")
        case "inProgress", "playStarted": return L12Copy.inProgress
        case "completed": return L12Copy.completed
        case "passEnded": return CheinCopy(zh: "已结束", en: "Ended")
        case "pendingPayment": return CheinCopy(zh: "待支付", en: "Awaiting payment")
        case "cancelled": return CheinCopy(zh: "已取消", en: "Canceled")
        case "activityCancelled": return CheinCopy(zh: "活动已取消", en: "Event canceled")
        case "expired": return CheinCopy(zh: "已过期", en: "Expired")
        case "refunding": return CheinCopy(zh: "退款中", en: "Refunding")
        case "refundReview": return CheinCopy(zh: "退款审核中", en: "Under review")
        case "refunded": return CheinCopy(zh: "退款成功", en: "Refund successful")
        case "manualRefund": return CheinCopy(zh: "人工售后", en: "Human after-sales support")
        case "nonRefundable": return CheinCopy(zh: "不可退款", en: "Non-refundable")
        default: return CheinCopy(zh: "状态待确认", en: "Status pending")
        }
    }

    static func recordKind(_ code: String) -> CheinCopy {
        switch code {
        case "explore": return L12Copy.freeExplore
        case "topic": return L12Copy.orienteering
        default: return CheinCopy(zh: "活动", en: "Event")
        }
    }

    static func record(_ value: L12LiveRecord) -> L12Record {
        let tone: L12Tone
        switch value.tab {
        case 2: tone = .success
        case 1: tone = .accent
        default: tone = .neutral
        }
        let verify: CheinCopy?
        if let verified = value.verified {
            verify = verified ? L12Copy.redeemed : L12Copy.awaitingRedeem
        } else {
            verify = nil
        }
        return L12Record(
            id: value.id,
            activityID: value.sourceID,
            name: copy(value.name),
            shortName: copy(value.name),
            status: recordState(value.state),
            tone: tone,
            tab: value.tab,
            date: copy(value.date),
            type: recordKind(value.kind),
            address: copy(value.address),
            verify: verify,
            voucher: value.voucher,
            img: value.cover
        )
    }

    /// Page state for a read: loading, normal, empty, error.
    static func state<T: Sendable>(_ load: CheinLoad<T>) -> String {
        switch load {
        case .loading: return "loading"
        case .loaded: return "normal"
        case .empty: return "empty"
        case .failed: return "error"
        }
    }
}

/// A cover: a remote picture from live data, else the bundled prototype picture. Missing, loading or failed is the
/// dark card with the symbol in ink2 (as 我的模板), never a light block: inside a stamp a see-through stand-in shows
/// the white stamp paper. Live products have no cover (`L12Data.cover` gives "").
struct L12Cover: View {
    let path: String

    var body: some View {
        if path.hasPrefix("https://") || path.hasPrefix("http://"), let url = URL(string: path) {
            CheinRemotePicture(url: url, symbol: "ticket", fill: CheinPaper.card, ink: CheinPaper.ink2)
        } else if path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            CheinPicturePlaceholder(.noAddress, symbol: "ticket", fill: CheinPaper.card, ink: CheinPaper.ink2)
        } else {
            CheinPicture(path)
                .background(CheinPaper.card)
        }
    }
}
