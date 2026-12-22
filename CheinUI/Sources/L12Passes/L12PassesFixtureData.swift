#if DEBUG
import Foundation
import CheinRoute
import CheinDesign

/// F11 fixture world: `L12PassesData` from `handoff/fixtures/fixture-events-1224.json` (Debug only).
/// Market, pass detail / order, membership, theme library and 我的参与 come from the file; gift claims and redeem codes
/// accept `FIXTURE-OK` and refuse anything else. Nothing reaches a server. Role blocks change points, the member card,
/// the membership page (leader / director active, merchant `merchant`) and empty the merchant's lists.
@MainActor
public final class L12PassesFixtureData: L12PassesData {
    public static let acceptedCode = "FIXTURE-OK"

    public let isSignedIn: Bool
    private let marketValue: L12LiveMarket
    private let buys: [String: L12LiveBuy]
    private let passOrders: [L12LivePassOrder]
    private let membershipValue: L12LiveMembership?
    private let themes: [L12LiveTheme]
    private let records: [L12LiveRecord]

    public init(_ doc: CheinFixtureNode) {
        let signedIn = doc.bool("signedIn", true)
        isSignedIn = signedIn
        var buys: [String: L12LiveBuy] = [:]
        let products: [L12LiveProduct] = doc.list("products").map { n in
            let id = n.str("id")
            switch n.str("buy") {
            case "signIn": buys[id] = .signIn
            case "unavailable": buys[id] = .unavailable(reason: n.optStr("reason"))
            default: buys[id] = .purchasesOff
            }
            return L12LiveProduct(id: id, kind: n.str("kind"), city: n.str("city"), name: n.str("name"),
                                  validity: n.str("validity"), seats: n.optStr("seats"), price: n.optStr("price"),
                                  points: n.optInt("points"), topics: n.strings("topics"), topicIDs: n.strings("topicIDs"),
                                  canGift: n.bool("canGift"), giftOnly: n.bool("giftOnly"))
        }
        self.buys = buys
        let orders: [L12LiveOrder] = doc.list("marketOrders").map { n in
            L12LiveOrder(orderNo: n.str("orderNo"), name: n.str("name"), status: n.str("status"), amount: n.str("amount"),
                         date: n.str("date"), opensPassOrder: n.bool("opensPassOrder"))
        }
        marketValue = L12LiveMarket(
            signedIn: signedIn,
            points: doc.optInt("points"),
            memberActive: doc.bool("memberActive"),
            memberLine: doc.optStr("memberLine"),
            purchasesEnabled: doc.bool("purchasesEnabled", true),
            products: products,
            orders: orders,
            giftsSent: doc.list("giftsSent").map { L12PassesFixtureData.gift($0) },
            giftsReceived: doc.list("giftsReceived").map { L12PassesFixtureData.gift($0) },
            redeemEnabled: doc.bool("redeemEnabled", true)
        )
        passOrders = doc.list("passOrders").map { n in
            L12LivePassOrder(orderNo: n.str("orderNo"), name: n.str("name"), sub: n.str("sub"),
                             pageState: n.str("pageState", "normal"), stateText: n.str("stateText"),
                             refundText: n.optStr("refundText"), refundAmount: n.optStr("refundAmount"),
                             refundTime: n.optStr("refundTime"), rejectReason: n.optStr("rejectReason"),
                             amount: n.str("amount"), paidAt: n.optStr("paidAt"), validTo: n.optStr("validTo"))
        }
        if let m = doc["membership"], case .fields = m {
            membershipValue = L12LiveMembership(
                pageState: m.str("pageState", "normal"),
                active: m.bool("active"),
                validTo: m.optStr("validTo"),
                daysTotal: m.optInt("daysTotal"),
                daysRemaining: m.optInt("daysRemaining"),
                libraryCount: m.optInt("libraryCount"),
                plans: m.list("plans").map { p in
                    L12LivePlan(code: p.str("code"), title: p.str("title"), price: p.str("price"), validDays: p.optInt("validDays"))
                },
                purchasesEnabled: m.bool("purchasesEnabled", true)
            )
        } else {
            membershipValue = nil
        }
        themes = doc.list("library").map { n in
            L12LiveTheme(id: n.str("id"), title: n.str("title"), city: n.str("city"), kind: n.int("kind"),
                         free: n.bool("free"), detail: n.str("detail"), tags: n.strings("tags"), cover: n.str("cover"))
        }
        records = doc.list("participations").map { n in
            L12LiveRecord(id: n.str("id"), sourceID: n.str("sourceID"), isTopic: n.bool("isTopic"), name: n.str("name"),
                          state: n.str("state", "unknown"), kind: n.str("kind", "activity"), date: n.str("date"),
                          address: n.str("address"), verified: n["verified"]?.boolValue, voucher: n.bool("voucher"),
                          cover: n.str("cover"), canCancel: n.bool("canCancel"))
        }
    }

    static func gift(_ n: CheinFixtureNode) -> L12LiveGift {
        L12LiveGift(id: n.str("id"), name: n.str("name"), status: n.str("status"), date: n.str("date"))
    }

    static let missing = "测试数据：找不到这条记录"

    // MARK: L12PassesData

    public func requestSignIn() {}

    public func market() async -> CheinLoad<L12LiveMarket> { .loaded(marketValue) }

    public func passDetail(productID: String) async -> CheinLoad<L12LivePassDetail> {
        guard let product = marketValue.products.first(where: { $0.id == productID }) else {
            return .failed(message: Self.missing)
        }
        return .loaded(L12LivePassDetail(product: product, buy: buys[productID] ?? .purchasesOff))
    }

    public func passOrder(orderNo: String) async -> CheinLoad<L12LivePassOrder> {
        guard let order = passOrders.first(where: { $0.orderNo == orderNo }) else { return .failed(message: Self.missing) }
        return .loaded(order)
    }

    public func membership() async -> CheinLoad<L12LiveMembership> {
        guard let membershipValue else { return .empty }
        return .loaded(membershipValue)
    }

    public func library(kind: String) async -> CheinLoad<[L12LiveTheme]> {
        let rows: [L12LiveTheme]
        switch kind {
        case "city": rows = themes.filter { $0.kind == 1 }
        case "free": rows = themes.filter { $0.kind == 2 }
        default: rows = themes
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func claimGift(token: String) async -> L12LiveClaim {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .missing }
        return trimmed == Self.acceptedCode ? .claimed : .failed(reason: "测试数据：礼物链接无效")
    }

    public func redeemEnabled() async -> Bool { marketValue.redeemEnabled }

    public func redeemCode(_ code: String) async -> L12LiveClaim {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed == Self.acceptedCode ? .claimed : .failed(reason: "测试数据：兑换码无效")
    }

    public func participations() async -> CheinLoad<[L12LiveRecord]> {
        records.isEmpty ? .empty : .loaded(records)
    }

    public func participation(id: String) async -> CheinLoad<L12LiveRecord> {
        guard let record = records.first(where: { $0.id == id }) else { return .failed(message: Self.missing) }
        return .loaded(record)
    }
}
#endif
