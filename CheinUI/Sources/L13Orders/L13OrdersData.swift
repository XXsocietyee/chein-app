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

/// What the server says a refund of one order gives back now (`api/registration/info`: `cancelRefundAmount` and
/// `refundInfo`). The refund page shows only these facts and reads them again right before it asks to confirm.
public struct L13RefundQuote: Sendable, Equatable {
    /// `refundInfo.refundable`: the server refunds this order by itself.
    public let refundable: Bool
    /// `refundInfo.manualReview`: the platform checks first; the app offers no refund.
    public let manualReview: Bool
    /// `cancelRefundAmount` in yuan; nil: no figure is shown.
    public let amount: Double?
    /// `refundInfo.ratio` as a whole percent when it is below 100 (0.5 is 50); nil for a full refund or none sent.
    public let percent: Int?
    /// `refundInfo.reason`, kept only as a Chinese sentence for people (the app's rule); nil otherwise.
    public let reason: String?
    /// The order's `currency` from the same read (ISO 4217, e.g. USD); nil is CNY.
    public let currency: String?

    public init(refundable: Bool, manualReview: Bool, amount: Double?, percent: Int?, reason: String?, currency: String? = nil) {
        self.refundable = refundable
        self.manualReview = manualReview
        self.amount = amount
        self.percent = percent
        self.reason = reason
        self.currency = currency
    }

    /// Only then the page draws the refund button.
    public var offersRefund: Bool { refundable && !manualReview }
}

/// The server's answer to a cancel-refund (`api/registration/cancel-refund`): its `msg` and `data`.
public struct L13RefundReceipt: Sendable, Equatable {
    /// `msg`, kept only as a Chinese sentence for people; nil: the page says its own line.
    public let message: String?
    /// `data.cashRefundAmount` in yuan; nil when the server sent none (no figure is shown).
    public let amount: Double?
    /// `data.cashRefundStatus` is SUCCESS: the money has arrived. Every other status is still on its way.
    public let arrived: Bool
    /// `data.cancellationStatus` or `data.cashRefundStatus` is MANUAL_REVIEW: the platform checks first, nothing was
    /// refunded yet. Code 200 alone never means refunded.
    public let manualReview: Bool
    /// The player's manual case says NO_REFUND: the platform decided that nothing is refunded.
    public let noRefund: Bool

    public init(message: String?, amount: Double?, arrived: Bool, manualReview: Bool, noRefund: Bool = false) {
        self.message = message
        self.amount = amount
        self.arrived = arrived
        self.manualReview = manualReview
        self.noRefund = noRefund
    }
}

/// The finished-explore facts of one paid explore order (`api/registration/explore-completion`), only as the server
/// states them (MP scene-member-order-detail `toCompletionView`): stamps, credited awards and the next edition.
public struct L13Completion: Sendable, Equatable {
    public struct Stamp: Sendable, Equatable {
        public let id: Int
        /// The server's chapter title; nil when it sent none (the page says 章节 n).
        public let title: String?
        public let collected: Bool
        public init(id: Int, title: String?, collected: Bool) {
            self.id = id
            self.title = title
            self.collected = collected
        }
    }

    public struct Award: Sendable, Equatable {
        public let title: String
        /// Nil: the server sent no figure, so none is shown (never 0).
        public let amount: Int?
        public init(title: String, amount: Int?) {
            self.title = title
            self.amount = amount
        }
    }

    public let completed: Bool
    public let required: Int
    public let redeemed: Int
    public let stamps: [Stamp]
    /// Empty while nothing is credited (`awards.credited` false or no rows).
    public let awards: [Award]
    /// `revisit.nextEdition.topicId`; nil when there is no next edition yet.
    public let nextTopicID: String?
    public let nextName: String?
    /// `MM-DD` of `nextEdition.startDate`, as the mini-program shows it; nil when the server sent none.
    public let nextStart: String?

    public init(completed: Bool, required: Int, redeemed: Int, stamps: [Stamp], awards: [Award],
                nextTopicID: String? = nil, nextName: String? = nil, nextStart: String? = nil) {
        self.completed = completed
        self.required = required
        self.redeemed = redeemed
        self.stamps = stamps
        self.awards = awards
        self.nextTopicID = nextTopicID
        self.nextName = nextName
        self.nextStart = nextStart
    }
}

/// A server-issued entry code for a ticket. Codes live in memory only.
public enum L13EntryCode: Sendable {
    case code(value: String, seconds: Int)
    /// A multi-seat order issues one seat at a time; the code is shown on the old seat chooser for now.
    case chooseSeat(count: Int)
    case needsSignIn
    /// O8: the ticket was already scanned (已签到). Shown as the used state; never retried, so a second
    /// check-in with the same ticket is refused.
    case alreadyUsed
    /// No answer from the server (connection): the page says its own line; a stated reason comes as `failed`.
    case unreachable
    /// The server's own sentence, shown as it is.
    case failed(message: String)
}

/// Where a coupon redeem code stands (`coupon-detail`), mapped from the app's reviewed coupon-code coordinator.
public enum L13CouponCodePhase: Sendable, Equatable {
    /// Issuing (or re-issuing after the code lapsed).
    case loading
    /// A server-issued code is on screen (`token` or `image`), counting down.
    case ready
    /// The coupon is not usable yet (`startsAt`); the session wakes itself at the start time.
    case waiting
    case failed
    /// The server switched code issuance off (source code 503); only an explicit retry asks again.
    case serviceDisabled
    /// This build has no approved coupon-code service; no request is sent.
    case off
    case used
    case expired
    /// Invalidated or no longer available.
    case void
    /// The shop withdrew the coupon, or it no longer exists (`coupon-detail` · revoked).
    case revoked
    case notMine
    case needsSignIn
    /// Background: the code is dropped until the page is active again.
    case paused
}

/// One read of the redeem-code session. Codes and images live in memory only.
public struct L13CouponCodeSnapshot: Sendable, Equatable {
    public var phase: L13CouponCodePhase
    /// Server token to encode as a QR, verbatim.
    public var token: String?
    /// Server QR image bytes, when the server sent an image instead of a token.
    public var image: Data?
    /// Seconds until the code refreshes; nil when no code is shown.
    public var seconds: Int?
    /// 核销状态暂未更新: the redemption poll slipped while a code is on screen (polling keeps running).
    public var pollDelayed: Bool
    /// Redemption time from the status poll (`used`).
    public var usedAt: String?
    /// Calendar day the coupon becomes usable (`waiting`).
    public var startsAt: String?

    public init(phase: L13CouponCodePhase, token: String? = nil, image: Data? = nil, seconds: Int? = nil,
                pollDelayed: Bool = false, usedAt: String? = nil, startsAt: String? = nil) {
        self.phase = phase
        self.token = token
        self.image = image
        self.seconds = seconds
        self.pollDelayed = pollDelayed
        self.usedAt = usedAt
        self.startsAt = startsAt
    }

    public static let loading = L13CouponCodeSnapshot(phase: .loading)
    public static let off = L13CouponCodeSnapshot(phase: .off)
}

/// A live redeem-code presentation for one coupon: issue, 1 s ticks (countdown, re-issue, redemption polling),
/// retry, background pause / resume, and end when the page goes away. The page calls `snapshot` after each step.
@MainActor
public protocol L13CouponCodeSession: AnyObject {
    var snapshot: L13CouponCodeSnapshot { get }
    /// Begin the presentation and issue the first code (MP coupon-qr issues on show, no confirm step).
    func start() async
    func tick() async
    func retry() async
    func pause()
    func resume() async
    func end()
}

/// Live data for the L13 pages (order-list, order-detail, refund, ticket-wallet, ticket-detail,
/// coupon-wallet, coupon-detail). The app registers `L13OrdersLive`; previews, CheinHost and tests
/// resolve nil and keep the prototype samples.
@MainActor
public protocol L13OrdersData: AnyObject {
    var access: L13Access { get }
    /// Who may read 票夹 only (`l13LoadTickets`); defaults to `access`. Orders, coupons and writes always use `access`.
    var ticketAccess: L13Access { get }
    /// True when this player can apply for invoices here (the app's invoice service is open for the account and
    /// market). Missing means false: order-detail then offers no 申请开票 row, never a way into 发票功能暂未开放.
    var invoicesOpen: Bool { get }
    /// `POST api/registration/list` (all pages), newest first.
    func orders() async -> CheinLoad<[L13Order]>
    /// `api/registration/info` for one order (deep links, refresh after a write).
    func order(id: String) async -> CheinLoad<L13Order>
    /// `/api/registration/my`, already filtered to the tickets the wallet holds (MP 票夹 rule F13).
    func tickets() async -> CheinLoad<[L13Ticket]>
    /// The own part of 票夹 (usable and refunding tickets, upcoming ones, or the failure). Defaults to `tickets()`.
    func walletOwn() async -> L13WalletOwn
    /// The claimed companion seats (MP 同伴席位), in the server's order; a failed read is no seats. Defaults to none.
    func walletSeats() async -> [L13Ticket]
    /// 我的队伍 of the tickets the last `walletOwn()` gave, by ticket id; read after they are on screen. Defaults to none.
    func walletTeams() async -> [String: L13TeamRef]
    /// The owner's coupon history (`coupon-wallet`).
    func coupons() async -> CheinLoad<[L13Coupon]>
    /// One coupon of the owner (`coupon-detail?id=`).
    func coupon(id: String) async -> CheinLoad<L13Coupon>
    /// 取消订单 for an unpaid order (`api/registration/cancel`).
    func cancelOrder(id: String) async -> L13WriteResult
    /// 取消并退款 for a paid order (`api/registration/cancel-refund`). The server refunds the whole order.
    func refundOrder(id: String) async -> L13WriteResult
    /// What a refund of this order gives back now, read fresh from the server. Defaults to `.empty` (no figure).
    func refundQuote(id: String) async -> CheinLoad<L13RefundQuote>
    /// 取消并退款 that is sent only while the server still states `expecting`; otherwise nothing is sent and the
    /// result is a refusal with our line. Defaults to `refundOrder(id:)`.
    func refundOrder(id: String, expecting: L13RefundQuote?) async -> L13WriteResult
    /// The server's answer to the last refund of this order that came back done; nil when there is none.
    func refundReceipt(id: String) -> L13RefundReceipt?
    /// 入场码 for a wallet ticket (`api/verify/dyncode/issue`).
    func entryCode(ticketID: String) async -> L13EntryCode
    /// 出示核销码 for one owned coupon (`coupon-detail?id=`); nil when the app has no coupon-code session to give.
    func couponCode(id: String) -> L13CouponCodeSession?
    /// 接收活动消息 for one order's organiser. Nil when this build has no consent write (the toggle keeps its
    /// local state); a refused or unknown result shows the page's consent-failed footer.
    func setEventMessages(orderID: String, on: Bool) async -> L13WriteResult?
    /// Stamps, rewards and next edition of a paid explore order (`api/registration/explore-completion`). Nil when
    /// the order has none, the read failed or this build has no reviewed reader: the page then shows no such block.
    func completion(id: String) async -> L13Completion?
}

public extension L13OrdersData {
    func couponCode(id: String) -> L13CouponCodeSession? { nil }
    func setEventMessages(orderID: String, on: Bool) async -> L13WriteResult? { nil }
    func completion(id: String) async -> L13Completion? { nil }
    /// Who may read 票夹 (ticket-wallet, ticket-detail). Every provider but the Debug fixture wallet uses `access`.
    var ticketAccess: L13Access { access }
    var invoicesOpen: Bool { false }
    func walletOwn() async -> L13WalletOwn {
        switch await tickets() {
        case .loaded(let rows): return L13WalletOwn(usable: rows, upcoming: [])
        case .empty: return L13WalletOwn(usable: [], upcoming: [])
        case .failed(let message): return L13WalletOwn(usable: [], upcoming: [], failure: message)
        case .loading: return L13WalletOwn(usable: [], upcoming: [], failure: "")
        }
    }
    func walletSeats() async -> [L13Ticket] { [] }
    func walletTeams() async -> [String: L13TeamRef] { [:] }
    func refundQuote(id: String) async -> CheinLoad<L13RefundQuote> { .empty }
    func refundOrder(id: String, expecting: L13RefundQuote?) async -> L13WriteResult { await refundOrder(id: id) }
    func refundReceipt(id: String) -> L13RefundReceipt? { nil }
}

/// The own tickets of one 票夹 read: usable (and refunding) ones, upcoming ones, or the read's failure message.
public struct L13WalletOwn: Sendable {
    public let usable: [L13Ticket]
    public let upcoming: [L13Ticket]
    /// Nil when the read came back.
    public let failure: String?
    /// QA-573: the read failed for lack of a connection, and this is the last list the server gave this account on
    /// this phone (`L13KeptWallet`). Nil for every other failure (a refusal, 401, 5xx) and when nothing is kept.
    public let kept: [L13Ticket]?

    public init(usable: [L13Ticket], upcoming: [L13Ticket], failure: String? = nil, kept: [L13Ticket]? = nil) {
        self.usable = usable
        self.upcoming = upcoming
        self.failure = failure
        self.kept = failure == nil ? nil : kept
    }

    var holdsTickets: Bool { failure == nil && !(usable.isEmpty && upcoming.isEmpty) }
}

/// QA-574 (c): the validity line of a ticket. Chinese as approved (`03.26 10:48 前有效`); English in the form of
/// the other L13 pages (`L13PageDate`, `Valid until Mar 26, 10:48`). `until` is the `MM.dd HH:mm` stamp.
public enum L13TicketDates {
    public static func validUntil(_ until: String) -> CheinCopy {
        CheinCopy(zh: "\(until) 前有效", en: "Valid until \(L13PageDate.text(until, lang: .en))")
    }

    /// The tag of a ticket that starts later: `3月26日开始` / `Starts Mar 26`.
    public static func starts(month: Int, day: Int) -> CheinCopy {
        let token: String = String(format: "%02d.%02d", month, day)
        let en: String = L13PageDate.text(token, lang: .en)
        return CheinCopy(zh: "\(month)月\(day)日开始", en: en == token ? "Starts \(month)/\(day)" : "Starts \(en)")
    }
}

/// QA-573: the last 票夹 list the server gave one account, kept on the phone so a player at the gate without a
/// signal still sees the tickets (title, time, place, state). Only for that account on that server (`accountID` and
/// `market` are written into the file and checked on read); removed at sign-out and account deletion
/// (`DeletedAccountLocalData.clearCaches` in the app). Never an entry code, a token, a QR picture, a phone number,
/// a play link or an order's facts: only the fields of `Row`.
public enum L13KeptWallet {
    /// One kept ticket: the words the card shows, nothing to act on.
    struct Row: Codable, Equatable {
        let id: String
        let titleZh: String
        let titleEn: String
        let placeZh: String
        let placeEn: String
        let stateZh: String?
        let stateEn: String?
        let timeZh: String?
        let timeEn: String?
        let tone: String
        let locked: Bool
        let completed: Bool
        let noGame: Bool
        let eventID: String?
        let topicID: String?
    }

    struct File: Codable {
        let version: Int
        let accountID: Int
        let market: String
        let rows: [Row]
    }

    static let version: Int = 1

    /// No connection at all, as the phone reports it (`URLError`): only then the kept list shows. An answer of the
    /// server (any code, 401, 5xx, an unreadable body) is never a missing connection.
    public static func isConnectionLoss(_ error: Error) -> Bool {
        guard let url = error as? URLError else { return false }
        switch url.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
             .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .timedOut:
            return true
        default:
            return false
        }
    }

    static func row(_ ticket: L13Ticket) -> Row {
        Row(id: ticket.id, titleZh: ticket.title.zh, titleEn: ticket.title.en,
            placeZh: ticket.subtitle.zh, placeEn: ticket.subtitle.en,
            stateZh: ticket.tag?.zh, stateEn: ticket.tag?.en,
            timeZh: ticket.expiry?.zh, timeEn: ticket.expiry?.en,
            tone: toneName(ticket.tone), locked: ticket.locked, completed: ticket.completed, noGame: ticket.noGame,
            eventID: ticket.eventID, topicID: ticket.topicID)
    }

    /// A kept ticket opens no play (no `play`), has no team and no order facts; its code is asked for fresh.
    static func ticket(_ row: Row) -> L13Ticket {
        let tag: CheinCopy? = row.stateZh.map { CheinCopy(zh: $0, en: row.stateEn ?? $0) }
        let expiry: CheinCopy? = row.timeZh.map { CheinCopy(zh: $0, en: row.timeEn ?? $0) }
        return L13Ticket(id: row.id, title: CheinCopy(zh: row.titleZh, en: row.titleEn),
                         subtitle: CheinCopy(zh: row.placeZh, en: row.placeEn), tag: tag, expiry: expiry,
                         tone: tone(row.tone), team: nil, orderID: row.id, locked: row.locked,
                         completed: row.completed, noGame: row.noGame, play: [:],
                         eventID: row.eventID, topicID: row.topicID)
    }

    private static func toneName(_ tone: L13Tone) -> String {
        switch tone {
        case .ok: return "ok"
        case .warn: return "warn"
        case .info: return "info"
        case .mute: return "mute"
        case .err: return "err"
        }
    }

    private static func tone(_ name: String) -> L13Tone {
        switch name {
        case "ok": return .ok
        case "warn": return .warn
        case "info": return .info
        case "err": return .err
        default: return .mute
        }
    }

    /// The file's bytes for this account's list. Companion seats are someone else's order and are never kept.
    static func encode(_ tickets: [L13Ticket], accountID: Int, market: String) -> Data? {
        guard accountID > 0, !market.isEmpty else { return nil }
        let rows: [Row] = tickets.filter { !$0.seat }.map { row($0) }
        let file = File(version: version, accountID: accountID, market: market, rows: rows)
        return try? JSONEncoder().encode(file)
    }

    /// The list in `data`, only when it belongs to this very account and market.
    static func decode(_ data: Data, accountID: Int, market: String) -> [L13Ticket]? {
        guard accountID > 0, !market.isEmpty,
              let file = try? JSONDecoder().decode(File.self, from: data),
              file.version == version, file.accountID == accountID, file.market == market else { return nil }
        return file.rows.map { ticket($0) }
    }
}

/// The file store of `L13KeptWallet`: one file per account and market under Application Support, out of backups,
/// written with complete file protection (as the private files of Core: `ProfileLocalCoverFileStore`).
public final class L13KeptWalletStore: @unchecked Sendable {
    public static let shared = L13KeptWalletStore(directory: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("L13KeptWallet", isDirectory: true))

    private let directory: URL?
    private let lock = NSLock()

    public init(directory: URL?) {
        self.directory = directory
    }

    /// A successful read replaces the kept list, also with an empty one.
    public func save(_ tickets: [L13Ticket], accountID: Int, market: String) {
        guard let path = file(accountID: accountID, market: market),
              let bytes = L13KeptWallet.encode(tickets, accountID: accountID, market: market) else { return }
        lock.lock()
        defer { lock.unlock() }
        guard let directory else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var root: URL = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? root.setResourceValues(values)
            #if os(iOS)
            try bytes.write(to: path, options: [.atomic, .completeFileProtection])
            #else
            try bytes.write(to: path, options: .atomic)
            #endif
        } catch {
            try? FileManager.default.removeItem(at: path)
        }
    }

    /// This account's kept list; nil when there is none or the file is another account's.
    public func load(accountID: Int, market: String) -> [L13Ticket]? {
        guard let path = file(accountID: accountID, market: market) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let bytes = try? Data(contentsOf: path) else { return nil }
        return L13KeptWallet.decode(bytes, accountID: accountID, market: market)
    }

    /// Sign-out and account deletion: every kept list goes.
    public func removeAll() {
        lock.lock()
        defer { lock.unlock() }
        guard let directory else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    private func file(accountID: Int, market: String) -> URL? {
        guard let directory, accountID > 0, !market.isEmpty else { return nil }
        let name: String = Data("\(market):\(accountID)".utf8).base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        return directory.appendingPathComponent("wallet-" + name + ".json", isDirectory: false)
    }
}

/// One read of 票夹: what the page shows, and whether the own tickets failed behind seats that still show.
public struct L13WalletRead: Sendable {
    public let load: CheinLoad<[L13Ticket]>
    /// The own tickets could not be read but claimed seats show: the page says the failure once (刷新失败).
    public let ownFailed: Bool

    public init(load: CheinLoad<[L13Ticket]>, ownFailed: Bool) {
        self.load = load
        self.ownFailed = ownFailed
    }
}

/// MP signup (`subpackageMember/signup/index.js` 293–300): claimed companion seats join the deck after the usable
/// tickets and before the upcoming ones, in the server's order. A failed seat read is an empty list (the tickets
/// show as before); seats with failed own tickets still show, and the failure is said once.
public enum L13WalletMerge {
    /// `ownFailure` is the own read's failure message (nil when it came back); `usable` / `upcoming` are then ignored.
    public static func merge(usable: [L13Ticket], upcoming: [L13Ticket], ownFailure: String?, seats: [L13Ticket]) -> L13WalletRead {
        if let ownFailure {
            if seats.isEmpty { return L13WalletRead(load: .failed(message: ownFailure), ownFailed: false) }
            return L13WalletRead(load: .loaded(seats), ownFailed: true)
        }
        let rows = usable + seats + upcoming
        return L13WalletRead(load: rows.isEmpty ? .empty : .loaded(rows), ownFailed: false)
    }
}

/// Copy the live pages need beyond the prototype's own lines.
enum L13LiveCopy {
    static let payUnavailable = CheinCopy(zh: "此版本暂不支持在 App 内支付", en: "Paying in the app isn't available in this version")
    static let writeUnknown = CheinCopy(zh: "提交结果未知，请稍后刷新订单查看", en: "We couldn't confirm the result. Refresh the order later to check")
    static let wholeOrderOnly = CheinCopy(zh: "退款将按整单办理", en: "The refund covers the whole order")
    static let codeSignIn = CheinCopy(zh: "登录后才能出示入场码", en: "Sign in to show the entry code")
    static let chooseSeat = CheinCopy(zh: "多人订单请在订单详情中按席位出示入场码", en: "For a group order, show each seat's code from the order details")
    static let couponCodeLoading = CheinCopy(zh: "正在生成核销码…", en: "Creating the redeem code…")
    static let couponCodePaused = CheinCopy(zh: "回到此页后自动刷新核销码", en: "The code refreshes when you come back to this page")
    static let couponServiceOff = CheinCopy(zh: "优惠券出示码暂不可用，请联系管理员", en: "Coupon codes are unavailable right now. Contact the admin")
    static let couponLogin = CheinCopy(zh: "登录已过期，请重新进入", en: "Your sign-in expired. Sign in again")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static func couponFrom(_ day: String) -> CheinCopy { CheinCopy(zh: "\(day) 起可用", en: "Available from \(day)") }
    static func couponUsedAt(_ time: String) -> CheinCopy { CheinCopy(zh: "\(time) 已核销", en: "Redeemed \(time)") }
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

    /// Reads one order (fresh `info`) and puts it into the list; returns the detail page's state
    /// (`normal` / `missing-param` / `error` / `signed-out`).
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
        case .empty:
            // No such order for this account: the prototype's 找不到这笔订单 block.
            return "missing-param"
        case .failed, .loading:
            return "error"
        }
    }

    /// 票夹: the own tickets and the claimed seats are read at the same time. Own tickets show as soon as they are
    /// read and the seats join when they come (`seatJoin`, taken by the wallet page with `l13JoinedSeats`, which
    /// keeps the shown card by id in the same step); only a player without an own ticket waits for the
    /// seats, so the empty wallet never shows too early. A failed own read over own tickets on screen keeps the
    /// deck as it is (#1088) and the caller says 刷新失败 once; seats alone over a failed read show only when no own
    /// ticket was shown.
    func l13LoadTickets(_ data: L13OrdersData) async -> String {
        liveTicketsOwnFailed = false
        seatJoin?.cancel()
        seatJoin = nil
        teamJoin?.cancel()
        teamJoin = nil
        if data.ticketAccess == .signedOut { liveTeams = [:] }
        if data.ticketAccess == .signedOut { return "signed-out" }
        seatGeneration += 1
        let generation = seatGeneration
        let seatRead = Task { @MainActor in await data.walletSeats() }
        let own = await data.walletOwn()
        // A read the page left: nothing stored, nothing said.
        guard !Task.isCancelled else {
            seatRead.cancel()
            return "cancelled"
        }
        if own.failure != nil, (liveTickets ?? []).contains(where: { !$0.seat }) {
            seatRead.cancel()
            return "error"
        }
        if own.holdsTickets {
            // On screen now, with the seats already shown kept in place until the new ones come.
            let shownSeats = (liveTickets ?? []).filter(\.seat)
            liveTickets = own.usable + shownSeats + own.upcoming
            seatJoin = Task { @MainActor [weak self] in
                let seats = await seatRead.value
                guard !Task.isCancelled, let self, self.seatGeneration == generation else { return nil }
                let read = L13WalletMerge.merge(usable: own.usable, upcoming: own.upcoming, ownFailure: nil, seats: seats)
                if case .loaded(let rows) = read.load { return rows }
                return nil
            }
            seatJoinCount += 1
            // The team rows come after the tickets: a slow or failed team read leaves the deck as it is.
            teamJoin = Task { @MainActor [weak self] in
                let teams: [String: L13TeamRef] = await data.walletTeams()
                guard !Task.isCancelled, let self, self.seatGeneration == generation else { return }
                self.liveTeams = teams
            }
            return "normal"
        }
        // QA-573: no connection, nothing on screen yet: the last list the server gave this account, read only.
        // An empty kept list has nothing to show at the gate: the error block with 重试 stays.
        if own.failure != nil, let kept = own.kept, !kept.isEmpty {
            seatRead.cancel()
            liveTickets = kept
            return "offline"
        }
        let seats = await seatRead.value
        guard !Task.isCancelled else { return "cancelled" }
        let read = L13WalletMerge.merge(usable: own.usable, upcoming: own.upcoming, ownFailure: own.failure, seats: seats)
        liveTicketsOwnFailed = read.ownFailed
        switch read.load {
        case .loaded(let rows):
            liveTickets = rows
            // Seats show over a failed own read: said once, the page's way (刷新失败).
            if read.ownFailed, !rows.isEmpty { toast(L13Copy.refreshFailedRetry, haptic: .error) }
            return rows.isEmpty ? "empty" : "normal"
        case .empty:
            liveTickets = []
            return "empty"
        case .failed, .loading:
            return "error"
        }
    }

    /// The deck of the last read with its seats, once they have come; nil when a newer read replaced it, it was
    /// taken already, or there is none. Nothing is stored here: the caller stores the list and keeps its card in
    /// one step (`L13TicketWalletView.joinSeats`).
    func l13JoinedSeats() async -> [L13Ticket]? {
        guard let join = seatJoin else { return nil }
        let generation = seatGeneration
        let rows = await join.value
        guard !Task.isCancelled, generation == seatGeneration, seatJoin != nil else { return nil }
        seatJoin = nil
        return rows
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
    @State private var signedOut = false

    var body: some View {
        Group {
            if signedOut {
                L13StatusBlock(title: L13Copy.ticketSignedOutTitle, detail: L13Copy.ticketSignedOutDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                    session.go(CheinLink.to("login"))
                }
            } else if failed {
                L13StatusBlock(title: L13Copy.walletError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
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
        if next == "signed-out" { signedOut = true }
    }
}
