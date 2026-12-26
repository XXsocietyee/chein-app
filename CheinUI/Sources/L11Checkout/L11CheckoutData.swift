import Foundation
import CheinRoute
import SwiftUI
import CheinDesign

// QA-201: live data for `activity-detail` and `official-detail`. The two pages read different tables:
// `activity-detail` is a normal activity (`cms_activity`, MP pages/activity/detail → `POST api/activity/info`, form
// field `id`), `official-detail` an official event (`official_event`, MP pages/activity/official-detail →
// `GET api/official/events/{id}`). Both reads are public, so a guest reads them without a token.
// Every field is optional: a field the server does not send is hidden, never filled with a sample.

/// Result of one detail read.
public enum L11LiveRead<Value: Sendable & Equatable>: Sendable, Equatable {
    case loaded(Value)
    /// The id does not exist (or is no longer public): 活动不存在.
    case notFound
    /// A club-only activity for a viewer outside the club: the server sends no body, only its gate sentence and the
    /// club's id (`clubId`, positive digits; nil when it sends none), which 查看俱乐部 opens.
    case clubOnly(message: String?, clubID: String? = nil)
    /// The host cancelled it and the server sends no body (`errorCode == ACTIVITY_CANCELLED`).
    case cancelled
    /// The same, and the server says this viewer has an order for it (`canViewOwnOrders`): 查看我的订单 opens the orders,
    /// where the refund shows (MP `cancelledHasOwnOrder` → subpackageMember/order/order).
    case cancelledWithOrder
    /// Offline, refused or unreadable. The page offers 重试.
    case failed
}

/// Where a loaded event stands. Drives the badge and the main button.
public enum L11LiveStage: String, Sendable, Equatable {
    case open, upcoming, full, ended, cancelled, paused
}

/// The main button of a loaded page.
public enum L11LiveAction: Sendable, Equatable {
    /// A guest: 登录后报名 sends them to sign in and back to this event.
    case signIn
    /// A signed-in viewer can open the app's existing live sign-up flow for this event.
    case signUp
    /// QA-521: a full ticket with a waitlist; opens the sign-up form on that ticket.
    case waitlist(L11LiveWaitlist)
    /// Already signed up: 已报名 (opens nothing).
    case signedUp
    /// The viewer hosts this event: 取消活动并退款 opens the reason form, never a sign-up (mini-program `isOwner`).
    case hostCancel
    /// No button that does anything: shown disabled with this reason.
    case unavailable(L11LiveCopy)
    /// Nothing to press: one plain sentence takes the button's place.
    case notice(L11LiveCopy)
}

/// Where the player stands on the waitlist of a full ticket: may join, is in the queue, or has a place held.
public enum L11LiveWaitlist: Sendable, Equatable {
    case join, waiting, offered

    /// HTML zzz-r2-1219f.js :125 加入候补; the other two open the same form.
    var title: CheinCopy {
        switch self {
        case .join: CheinCopy(zh: "加入候补", en: "Join waitlist")
        case .waiting: CheinCopy(zh: "查看候补", en: "View waitlist")
        case .offered: CheinCopy(zh: "确认名额", en: "Confirm your spot")
        }
    }
}

/// A server sentence of a refusal or a gate, as a page may show it: on the Chinese page only a sentence with Chinese
/// characters, at most 80 of them, that names no "exception" or "error"; the English page always has its own line.
public enum L11ServerSentence {
    public static let limit = 80

    public static func shown(_ server: String?, _ lang: CheinLang, zh: String, en: String) -> String {
        guard lang != .en, let text = usable(server) else { return lang == .en ? en : zh }
        return text
    }

    /// The trimmed sentence when it may be shown on the Chinese page; nil otherwise.
    public static func usable(_ server: String?) -> String? {
        let text = server?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty, text.count <= limit else { return nil }
        let lower = text.lowercased()
        guard !lower.contains("exception"), !lower.contains("error") else { return nil }
        let han = text.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value)
        }
        return han ? text : nil
    }
}

/// Server text is shown as is in both languages; app sentences carry both.
public struct L11LiveCopy: Sendable, Equatable {
    public let zh: String
    public let en: String
    public init(zh: String, en: String) { self.zh = zh; self.en = en }
    public init(server text: String) { zh = text; en = text }
    func text(_ lang: CheinLang) -> String { lang == .en ? en : zh }
}

public struct L11LiveTicket: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    /// nil: the server sent no price (no price is shown). 0: free.
    public let price: Double?
    /// nil: unknown stock (no count is shown).
    public let left: Int?
    public let when: String?
    public let closed: Bool
    /// The ticket's own text (`description`); nil draws nothing.
    public let detail: String?
    /// 报名截止 (`signupDeadline`), already worded for the page; nil draws nothing.
    public let deadline: String?

    public init(id: String, name: String, price: Double?, left: Int?, when: String?, closed: Bool,
                detail: String? = nil, deadline: String? = nil) {
        self.id = id; self.name = name; self.price = price; self.left = left; self.when = when; self.closed = closed
        self.detail = detail; self.deadline = deadline
    }

    public var soldOut: Bool { left.map { $0 <= 0 } ?? false }
}

/// One linked play template of an activity (`memberTemplateList`, MP 关联玩法模板).
public struct L11LivePlay: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    /// Players as the server words them without 人 (`4-6`); nil draws nothing.
    public let players: String?
    public let minutes: Int?
    /// The public template id (`api/template/info`); nil leaves the row a label.
    public let templateID: String?

    public init(id: String, title: String, players: String?, minutes: Int?, templateID: String?) {
        self.id = id; self.title = title; self.players = players; self.minutes = minutes
        self.templateID = L11LiveIDs.valid(templateID)
    }
}

public struct L11LiveActivity: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let coverURL: String?
    public let stage: L11LiveStage
    /// Server `stateText` (进行中 / 即将开始 …); nil falls back to the stage word.
    public let statusText: String?
    public let dateText: String?
    public let category: String?
    public let place: String?
    /// The full address behind `place` (`address`), for the meeting-point sheet; nil when the server sends none (QA-467).
    public let address: String?
    /// The event's own point, so a map opens the place itself and not a search for its name.
    public let point: CheinMapPoint?
    public let joined: Int?
    /// Average rating as text, only when the server sent reviews to back it.
    public let rating: String?
    public let reviewCount: Int?
    public let about: String?
    public let host: String?
    public let hostIsShop: Bool
    /// The host's member id (`collaboratorsList[0].memberId`, positive digits): 主理人 / 主办方 opens that player's page,
    /// as the mini-program's `goUserInfo` does. Nil leaves the row without a tap.
    public let hostMemberID: String?
    public let tickets: [L11LiveTicket]
    /// Up to five review rows the server sent with the read (`commentList`), in its order.
    public let reviews: [L11LiveReview]
    /// 玩法: the linked play templates, in the server's order.
    public let plays: [L11LivePlay]
    /// The host's reason (`cancelReason`), only on a cancelled event; shown as the host wrote it.
    public let cancelReason: String?
    /// A signed-in viewer signed up (`isSignUp == 1`): the cancelled row leads to the orders, where the refund shows.
    public let hasOwnOrder: Bool
    public private(set) var action: L11LiveAction
    /// The server id of the event's theme (`topicId`, positive only); nil when the event has none.
    public let topicID: String?

    public func with(action: L11LiveAction) -> L11LiveActivity {
        var copy = self
        copy.action = action
        return copy
    }

    /// Every ticket costs 0. A sold ticket keeps its price on the server, so nobody has paid for this event.
    var isFree: Bool { !tickets.isEmpty && tickets.allSatisfy { $0.price == 0 } }

    public init(id: String, name: String, coverURL: String?, stage: L11LiveStage, statusText: String?, dateText: String?,
                category: String?, place: String?, joined: Int?, rating: String?, reviewCount: Int?, about: String?,
                host: String?, hostIsShop: Bool, tickets: [L11LiveTicket], action: L11LiveAction, topicID: String? = nil,
                address: String? = nil, point: CheinMapPoint? = nil, hostMemberID: String? = nil, reviews: [L11LiveReview] = [],
                cancelReason: String? = nil, hasOwnOrder: Bool = false, plays: [L11LivePlay] = []) {
        self.id = id; self.name = name; self.coverURL = coverURL; self.stage = stage; self.statusText = statusText
        self.dateText = dateText; self.category = category; self.place = place; self.joined = joined
        self.rating = rating; self.reviewCount = reviewCount; self.about = about; self.host = host
        self.hostIsShop = hostIsShop; self.tickets = tickets; self.action = action; self.topicID = topicID
        self.address = address; self.point = point; self.hostMemberID = L11LiveIDs.valid(hostMemberID)
        self.reviews = reviews
        self.cancelReason = cancelReason; self.hasOwnOrder = hasOwnOrder
        self.plays = plays
    }
}

public struct L11LiveMission: Sendable, Equatable, Identifiable {
    /// What a tap on the task does (MP official-detail `onMissionTap`), decided by the app from the server's task.
    public enum Kind: Sendable, Equatable {
        /// Verified already, or a plain row of an old event: the tap does nothing.
        case plain
        /// `canVerifyArrival`: the roam with this event and task.
        case arrival(code: String)
        /// `THEME_VERIFIED_FINISH` with its bound theme's server id.
        case theme(topicID: String)
        /// A supported task the server syncs by itself (also a theme task without a usable id).
        case automatic
        /// A task type the server cannot verify.
        case unsupported
    }

    public let id: String
    public let title: String
    public let detail: String?
    public let done: Bool?
    public let kind: Kind
    public init(id: String, title: String, detail: String?, done: Bool?, kind: Kind = .plain) {
        self.id = id; self.title = title; self.detail = detail; self.done = done; self.kind = kind
    }
}

/// The next step of a signed-up player in a running official event (MP official-detail `_cta`), for the dock.
public enum L11LiveOfficialNext: Sendable, Equatable {
    /// 去漫游 · 验证到达 (new events) or 去点亮 · 点亮城市 (old events with roam).
    case roam(light: Bool)
    /// 完成绑定主题后自动同步: the first unfinished bound theme.
    case theme(topicID: String)
}

/// The player's part of an official event's attendance (MP `event-attendance` player view), read signed in.
public struct L11LiveAttendance: Sendable, Equatable {
    public enum CheckIn: Sendable, Equatable {
        case done(at: String)
        case closed
        case opensAt(String)
        case open
    }

    /// Meeting place name and its line (`12月20日 19:00 · 外滩源集合`); nil leaves the row out.
    public let meetName: String?
    public let meetLine: CheinCopy?
    /// The meeting point (GCJ-02), so the map opens the place itself; nil searches the name.
    public let point: CheinMapPoint?
    public let address: String?
    public let hostName: String?
    /// `tel:` of the host's number on file; nil leaves the call row out.
    public let dial: URL?
    /// Nil before a check-in window exists or when the player's entry is not active.
    public let checkIn: CheckIn?
    public let bib: String?
    /// The server's picture of the player's code (https only); nil until a code was issued.
    public let codePicture: String?
    public let hasCode: Bool

    public init(meetName: String?, meetLine: CheinCopy?, point: CheinMapPoint?, address: String?, hostName: String?, dial: URL?,
                checkIn: CheckIn?, bib: String?, codePicture: String?, hasCode: Bool) {
        self.meetName = meetName; self.meetLine = meetLine; self.point = point; self.address = address
        self.hostName = hostName; self.dial = dial; self.checkIn = checkIn; self.bib = bib
        self.codePicture = codePicture; self.hasCode = hasCode
    }
}

public enum L11LiveAttendanceRead: Sendable, Equatable {
    case loaded(L11LiveAttendance)
    /// Signed out, an old event, or no attendance for this viewer: the section stays out.
    case absent
    /// Offline, refused or unreadable: 集合信息加载失败 · 重试.
    case failed
}

/// The four results of a write on this page.
public enum L11LiveWriteResult: Sendable, Equatable {
    case done
    /// The server said no; its sentence when it sent one.
    case refused(String?)
    /// No answer: it may have arrived, so the page reads again and claims nothing.
    case unconfirmed
    case signedOut
}

public struct L11LiveOfficialEvent: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let coverURL: String?
    public let stage: L11LiveStage
    public let city: String?
    /// The server's category (城市探索); nil leaves it out of the kicker.
    public let category: String?
    public let dateText: String?
    public let participants: Int?
    public let story: String?
    public let missions: [L11LiveMission]
    /// The server's own pause / recruitment-closed sentence, when it sends one.
    public let notice: String?
    public let action: L11LiveAction
    /// The server says this viewer is signed up: the status word reads 已报名.
    public let signedUp: Bool
    /// The signed-up player's next step while the event runs; nil keeps the dock's own word.
    public let next: L11LiveOfficialNext?
    /// A new (V2) event: it has attendance and verifiable tasks.
    public let hasAttendance: Bool

    public init(id: String, title: String, subtitle: String?, coverURL: String?, stage: L11LiveStage, city: String?,
                dateText: String?, participants: Int?, story: String?, missions: [L11LiveMission], notice: String?,
                action: L11LiveAction, signedUp: Bool = false, next: L11LiveOfficialNext? = nil,
                hasAttendance: Bool = false, category: String? = nil) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.coverURL = coverURL; self.stage = stage
        self.city = city; self.category = category; self.dateText = dateText; self.participants = participants; self.story = story
        self.missions = missions; self.notice = notice; self.action = action; self.signedUp = signedUp
        self.next = next; self.hasAttendance = hasAttendance
    }
}

/// The app's live sign-up for one official event, handed over as views like `registration(activityID:)`: CheinUI cannot
/// import Core. The page only places them.
public struct L11LiveOfficialSignup {
    /// The kept request or its result, above everything else. Empty while there is neither.
    public let recovery: AnyView
    /// 安全须知 with its unchecked consent. Empty when the event has none.
    public let safety: AnyView
    /// The main button, for the dock.
    public let button: AnyView

    public init(recovery: AnyView, safety: AnyView, button: AnyView) {
        self.recovery = recovery; self.safety = safety; self.button = button
    }
}

/// The app registers one live implementation (`App/CheinDataL11CheckoutLive.swift`). With none registered (previews,
/// CheinHost, tests) the pages keep the standalone preview or the honest unavailable page.
@MainActor
public protocol L11CheckoutData: AnyObject {
    var isSignedIn: Bool { get }
    func activity(id: String) async -> L11LiveRead<L11LiveActivity>
    /// The waitlist this player may use on a full ticket of the event just read; nil: none, or no answer.
    func waitlist(for event: L11LiveActivity) async -> L11LiveWaitlist?
    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent>
    /// The app's existing live sign-up flow for the activity last read with this id, or nil when there is none.
    func registration(activityID: String) -> AnyView?
    /// The app's existing live sign-up for the official event last read with this id, or nil when there is none.
    /// `refresh` reads the event again and shows it; false when the read failed (the page keeps what it showed).
    func officialSignup(eventID: String, refresh: @escaping @MainActor () async -> Bool) -> L11LiveOfficialSignup?
    /// The host's own event: how many paid players a cancel would refund, then the cancel itself.
    func hostCancelPreview(activityID: String) async -> L11LiveHostCancelPreview
    func cancelHostedActivity(activityID: String, reason: String) async -> L11LiveHostCancelResult
    /// Hands the event (and a task) to the roam before the page switches to it (MP `goRoam(missionCode)`).
    func handOfficialEventToRoam(eventID: String, missionCode: String?)
    /// 集合与联系 and 到场签到 of the signed-in player (`GET api/official/events/{id}/attendance`, `GET api/play/contact`).
    func officialAttendance(eventID: String) async -> L11LiveAttendanceRead
    /// 出示我的签到码 / 轻点重试: the server issues this player's code (`attendance-claim`).
    func claimCheckInCode(eventID: String) async -> L11LiveWriteResult
    /// 更换签到码 (`attendance-rotate`): the old code stops working, the check-in record stays.
    func rotateCheckInCode(eventID: String) async -> L11LiveWriteResult
    /// 写评价 is offered for this activity: the route is open and the app's review writer is set up.
    func reviewWriteOpen(activityID: String) -> Bool
    /// Photos can be added to a review (the upload route and uploader exist).
    var reviewPhotosOpen: Bool { get }
    /// 发布 (`api/comment/add`, owner type 2). After a lost answer the same request is sent again, never a second one.
    func postReview(activityID: String, rating: Int, text: String, photos: [String]) async -> L11ReviewWriteResult
    func uploadReviewPhoto(_ data: Data) async -> L11ReviewPhotoResult
}

public extension L11CheckoutData {
    func waitlist(for event: L11LiveActivity) async -> L11LiveWaitlist? { nil }
    func officialSignup(eventID: String, refresh: @escaping @MainActor () async -> Bool) -> L11LiveOfficialSignup? { nil }
    func hostCancelPreview(activityID: String) async -> L11LiveHostCancelPreview { .refused(nil) }
    func cancelHostedActivity(activityID: String, reason: String) async -> L11LiveHostCancelResult { .refused(nil) }
    func handOfficialEventToRoam(eventID: String, missionCode: String?) {}
    func officialAttendance(eventID: String) async -> L11LiveAttendanceRead { .absent }
    func claimCheckInCode(eventID: String) async -> L11LiveWriteResult { .unconfirmed }
    func rotateCheckInCode(eventID: String) async -> L11LiveWriteResult { .unconfirmed }
}

enum L11LiveIDs {
    /// 查看报名: the wallet opens on this event's ticket (`L13TicketWalletView.focus`), else on its first card.
    static func walletParams(event id: String?) -> [String: String] {
        guard let id = id.flatMap({ valid($0) }) else { return [:] }
        return ["focusId": "activity-" + id]
    }

    /// Both tables use positive numeric ids. Anything else is an incomplete link and is never sent.
    static func valid(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...18).contains(trimmed.count), trimmed.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int64(trimmed), value > 0 else { return nil }
        return String(value)
    }
}

/// The L11 pages that have a live read. Checkout, the receipt and the participant picker stay unavailable in the live app.
public enum L11LiveDetailRoute {
    public static let pageIDs: Set<String> = ["activity-detail", "official-detail"]
    public static func isLive(_ pageID: String) -> Bool { pageIDs.contains(pageID) }
}
