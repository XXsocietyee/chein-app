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

    public init(id: String, name: String, price: Double?, left: Int?, when: String?, closed: Bool) {
        self.id = id; self.name = name; self.price = price; self.left = left; self.when = when; self.closed = closed
    }

    public var soldOut: Bool { left.map { $0 <= 0 } ?? false }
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
    public let tickets: [L11LiveTicket]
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
                address: String? = nil, point: CheinMapPoint? = nil) {
        self.id = id; self.name = name; self.coverURL = coverURL; self.stage = stage; self.statusText = statusText
        self.dateText = dateText; self.category = category; self.place = place; self.joined = joined
        self.rating = rating; self.reviewCount = reviewCount; self.about = about; self.host = host
        self.hostIsShop = hostIsShop; self.tickets = tickets; self.action = action; self.topicID = topicID
        self.address = address; self.point = point
    }
}

public struct L11LiveMission: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String?
    public let done: Bool?
    public init(id: String, title: String, detail: String?, done: Bool?) {
        self.id = id; self.title = title; self.detail = detail; self.done = done
    }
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

    public init(id: String, title: String, subtitle: String?, coverURL: String?, stage: L11LiveStage, city: String?,
                dateText: String?, participants: Int?, story: String?, missions: [L11LiveMission], notice: String?,
                action: L11LiveAction, signedUp: Bool = false, category: String? = nil) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.coverURL = coverURL; self.stage = stage
        self.city = city; self.category = category; self.dateText = dateText; self.participants = participants; self.story = story
        self.missions = missions; self.notice = notice; self.action = action; self.signedUp = signedUp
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
}

public extension L11CheckoutData {
    func waitlist(for event: L11LiveActivity) async -> L11LiveWaitlist? { nil }
    func officialSignup(eventID: String, refresh: @escaping @MainActor () async -> Bool) -> L11LiveOfficialSignup? { nil }
    func hostCancelPreview(activityID: String) async -> L11LiveHostCancelPreview { .refused(nil) }
    func cancelHostedActivity(activityID: String, reason: String) async -> L11LiveHostCancelResult { .refused(nil) }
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
