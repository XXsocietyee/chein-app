import Foundation
import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import CheinRoute
import CheinDesign

/// Who may open 我的订单 / 票夹 / 优惠券 right now.
public enum L13Access: Sendable {
    /// Guest: the pages show their signed-out state and the deferred sign-in.
    case signedOut
    /// A merchant account: 我的订单 shows the prototype's no-permission state (MP order.js redirects to 我的项目).
    case noPermission
    case allowed
}

/// Outcome of a write (cancel, cancel-and-refund). Writes go through the app's existing reviewed services only.
public enum L13WriteResult: Sendable {
    case done
    case needsSignIn
    /// The server or the review gate refused it; `message` is shown as is (already localized by the app).
    case refused(message: String)
    /// The request may or may not have reached the server. The page tells the player to check again later.
    case unknown
}

/// A server-issued entry code for a ticket. Codes live in memory only.
public enum L13EntryCode: Sendable {
    case code(value: String, seconds: Int)
    /// A multi-seat order issues one seat at a time; the code is shown on the old seat chooser for now.
    case chooseSeat(count: Int)
    case needsSignIn
    case failed(message: String)
}

/// Live data for the L13 pages (order-list, order-detail, refund, ticket-wallet, ticket-detail,
/// coupon-wallet, coupon-detail). The app registers `L13OrdersLive`; previews, CheinHost and tests
/// resolve nil and keep the prototype samples.
@MainActor
public protocol L13OrdersData: AnyObject {
    var access: L13Access { get }
    /// `POST api/registration/list` (all pages), newest first.
    func orders() async -> CheinLoad<[L13Order]>
    /// `api/registration/info` for one order (deep links, refresh after a write).
    func order(id: String) async -> CheinLoad<L13Order>
    /// `/api/registration/my`, already filtered to the tickets the wallet holds (MP 票夹 rule F13).
    func tickets() async -> CheinLoad<[L13Ticket]>
    /// The owner's coupon history (`coupon-wallet`).
    func coupons() async -> CheinLoad<[L13Coupon]>
    /// One coupon of the owner (`coupon-detail?id=`).
    func coupon(id: String) async -> CheinLoad<L13Coupon>
    /// 取消订单 for an unpaid order (`api/registration/cancel`).
    func cancelOrder(id: String) async -> L13WriteResult
    /// 取消并退款 for a paid order (`api/registration/cancel-refund`). The server refunds the whole order.
    func refundOrder(id: String) async -> L13WriteResult
    /// 入场码 for a wallet ticket (`api/verify/dyncode/issue`).
    func entryCode(ticketID: String) async -> L13EntryCode
}

/// Copy the live pages need beyond the prototype's own lines.
enum L13LiveCopy {
    static let payUnavailable = CheinCopy(zh: "此版本暂不支持在 App 内支付", en: "Paying in the app isn't available in this version")
    static let writeUnknown = CheinCopy(zh: "提交结果未知，请稍后刷新订单查看", en: "We couldn't confirm the result. Refresh the order later to check")
    static let wholeOrderOnly = CheinCopy(zh: "退款将按整单办理", en: "The refund covers the whole order")
    static let codeSignIn = CheinCopy(zh: "登录后才能出示入场码", en: "Sign in to show the entry code")
    static let chooseSeat = CheinCopy(zh: "多人订单请在订单详情中按席位出示入场码", en: "For a group order, show each seat's code from the order details")
    static let couponCodeLater = CheinCopy(zh: "核销码暂未开放，请到店出示券名核销", en: "The redeem code isn't available yet. Show the coupon name at the shop")
}

@MainActor
extension L13Session {
    /// Reads every order and stores it; returns the page state to show (`normal` / `empty` / `error`).
    func l13LoadOrders(_ data: L13OrdersData) async -> String {
        switch data.access {
        case .signedOut: return "signed-out"
        case .noPermission: return "no-permission"
        case .allowed: break
        }
        switch await data.orders() {
        case .loaded(let rows):
            orders = rows
            return rows.isEmpty ? "empty" : "normal"
        case .empty:
            orders = []
            return "empty"
        case .failed, .loading:
            return "error"
        }
    }

    /// Reads one order (fresh `info`) and puts it into the list; returns the detail page's state.
    func l13LoadOrder(_ data: L13OrdersData, id: String) async -> String {
        if data.access == .signedOut { return "signed-out" }
        switch await data.order(id: id) {
        case .loaded(let row):
            if let index = orders.firstIndex(where: { $0.id == row.id }) {
                orders[index] = row
            } else {
                orders.insert(row, at: 0)
            }
            return "normal"
        case .empty, .failed, .loading:
            return "error"
        }
    }

    func l13LoadTickets(_ data: L13OrdersData) async -> String {
        if data.access == .signedOut { return "signed-out" }
        switch await data.tickets() {
        case .loaded(let rows):
            liveTickets = rows
            return rows.isEmpty ? "empty" : "normal"
        case .empty:
            liveTickets = []
            return "empty"
        case .failed, .loading:
            return "error"
        }
    }

    func l13LoadCoupons(_ data: L13OrdersData) async -> String {
        switch data.access {
        case .signedOut: return "signed-out"
        case .noPermission, .allowed: break
        }
        switch await data.coupons() {
        case .loaded(let rows):
            liveCoupons = rows
            return rows.isEmpty ? "empty" : "normal"
        case .empty:
            liveCoupons = []
            return "empty"
        case .failed, .loading:
            return "error"
        }
    }

    /// Coupon detail: the state the page opens in for this coupon.
    func l13LoadCoupon(_ data: L13OrdersData, id: String) async -> String {
        if data.access == .signedOut { return "error" }
        switch await data.coupon(id: id) {
        case .loaded(let row):
            var rows = liveCoupons ?? []
            if let index = rows.firstIndex(where: { $0.id == row.id }) { rows[index] = row } else { rows.append(row) }
            liveCoupons = rows
            return row.screenState
        case .empty:
            return "not-mine"
        case .failed, .loading:
            return "error"
        }
    }

    /// Applies a write result: toast, and on success re-reads the order so the page shows the server state.
    func l13Finish(_ result: L13WriteResult, orderID: String, success: CheinCopy, data: L13OrdersData) async -> Bool {
        switch result {
        case .done:
            _ = await l13LoadOrder(data, id: orderID)
            toast(success, haptic: .success)
            return true
        case .needsSignIn:
            toast(L13Copy.signedOutTitle, haptic: .warning)
            go("login")
            return false
        case .refused(let message):
            toast(CheinCopy(zh: message, en: message), haptic: .error)
            return false
        case .unknown:
            toast(L13LiveCopy.writeUnknown, haptic: .warning)
            return false
        }
    }
}

/// A scannable QR for a live, server-issued code (the prototype's `L13QRCode` is decorative art).
struct L13LiveQR: View {
    let text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let image = L13LiveQR.render(text) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(1, contentMode: .fit)
            } else {
                CheinColor.primaryFill
            }
        }
        .background(CheinColor.primaryFill)
        .accessibilityLabel(Text(CheinCopy(zh: "入场码", en: "Entry code").text(lang)))
    }

    static func render(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return CIContext().createCGImage(scaled, from: scaled.extent)
    }
}

/// `ticket-detail` opened before the wallet was read (a deep link): read it, then the page re-renders.
struct L13TicketDetailLoading: View {
    @EnvironmentObject private var session: L13Session
    @State private var failed = false

    var body: some View {
        Group {
            if failed {
                L13StatusBlock(title: L13Copy.walletError, detail: L13Copy.walletErrorDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                    failed = false
                    Task { await load() }
                }
            } else {
                L13Skeleton(detail: true)
            }
        }
        .modifier(L13Chrome(title: L13Copy.tickets, showsHeading: false, clear: true, trailing: nil))
        .task { await load() }
    }

    private func load() async {
        guard let data = session.data else { return }
        let next = await session.l13LoadTickets(data)
        if next == "error" { failed = true }
        if next == "signed-out" { session.liveTickets = [] }
    }
}
