import Foundation
import CheinRoute

// Live data for journey-seats (开局大厅, the buyer's lobby of a multi-seat ticket).
//
// The app registers `L05JourneySeatsData` (App/CheinDataL05JourneySeatsLive.swift), a thin adapter around the older
// `PlayerJourneySeatsModel`: the same reads (seats, topic head, choices, own profile), the same three writes (seat
// invitation, withdraw, hand-over by phone) with the same retained request ids, in the same order and behind the
// same guards. The seat link the invitation answer carries never comes into this page's values: the share sheet
// reads it once from the opened lobby (`l05InviteLink`). Nothing here is a Core type.

/// The state of one seat, as the server sends it.
public enum L05SeatKind: String, Sendable, Equatable {
    case me, verified, reserved, open, expired, invited, claimed
}

/// One seat circle of `.§seats`.
public struct L05SeatCircle: Sendable, Equatable, Identifiable {
    public var no: Int
    public var kind: L05SeatKind
    /// `https://` only; only for the buyer's own seat.
    public var avatar: String?
    /// The buyer's letter when there is no picture.
    public var initial: String?
    /// An open seat the buyer can invite into.
    public var tappable: Bool
    public var id: Int { no }

    public init(no: Int, kind: L05SeatKind, avatar: String? = nil, initial: String? = nil, tappable: Bool = false) {
        self.no = no
        self.kind = kind
        self.avatar = avatar
        self.initial = initial
        self.tappable = tappable
    }
}

/// A row under 已邀请: a seat waiting to be claimed, or taken by a companion. Never the buyer's own seat.
public struct L05SeatInvited: Sendable, Equatable, Identifiable {
    /// The server's invitation id (digits), or `seat-<no>` when the row has none (then it cannot be withdrawn).
    public var id: String
    public var no: Int
    public var kind: L05SeatKind
    /// The time the waiting link stops working (China time, formatted by the app).
    public var expires: String?
    public var canCancel: Bool
    /// A seat handed over by phone: 称呼 and the number as the server masked it. Shown only to the buyer.
    public var who: String?

    public init(id: String, no: Int, kind: L05SeatKind, expires: String? = nil, canCancel: Bool = false, who: String? = nil) {
        self.id = id
        self.no = no
        self.kind = kind
        self.expires = expires
        self.canCancel = canCancel
        self.who = who
    }
}

public struct L05SeatsContent: Sendable, Equatable {
    /// The route or topic name (the cover title). Nil leaves the cover out with its picture.
    public var title: String?
    /// `https://` only.
    public var cover: String?
    /// The buyer's own name (以 X 身份游玩). Nil leaves the row out.
    public var meName: String?
    /// More than one seat: 一起玩的人, 怎么玩 and 已邀请 are drawn.
    public var showsParty: Bool
    public var occupied: Int?
    public var seatCount: Int?
    public var circles: [L05SeatCircle]
    public var canInvite: Bool
    public var openCount: Int
    public var invited: [L05SeatInvited]
    /// The server's play modes (shown, not chosen here).
    public var modes: [L05LandingMode]
    /// Open seats (not seat 1) the buyer may hand to a companion by phone.
    public var transferable: [Int]
    /// The last invitation or withdrawal was refused, in the server's own words (or the old screen's fallback).
    public var actionError: String?
    /// The last invitation got no clear answer: 结果还没确认，请稍后查询 with 查询结果 (the same request again).
    public var unconfirmed: Bool
    /// An invitation or withdrawal is on its way: no second one.
    public var writing: Bool
    /// The server issued a seat link that has not gone out yet (the link itself stays in the lobby).
    public var hasInviteLink: Bool
    /// 去起点 has a play to open (the ticket's topic, and the activity for an activity ticket).
    public var canGoToStart: Bool

    public init(title: String? = nil, cover: String? = nil, meName: String? = nil, showsParty: Bool = false,
                occupied: Int? = nil, seatCount: Int? = nil, circles: [L05SeatCircle] = [], canInvite: Bool = false,
                openCount: Int = 0, invited: [L05SeatInvited] = [], modes: [L05LandingMode] = [], transferable: [Int] = [],
                actionError: String? = nil, unconfirmed: Bool = false, writing: Bool = false, hasInviteLink: Bool = false,
                canGoToStart: Bool = false) {
        self.title = title
        self.cover = cover
        self.meName = meName
        self.showsParty = showsParty
        self.occupied = occupied
        self.seatCount = seatCount
        self.circles = circles
        self.canInvite = canInvite
        self.openCount = openCount
        self.invited = invited
        self.modes = modes
        self.transferable = transferable
        self.actionError = actionError
        self.unconfirmed = unconfirmed
        self.writing = writing
        self.hasInviteLink = hasInviteLink
        self.canGoToStart = canGoToStart
    }
}

/// The lobby as the page draws it.
public enum L05SeatsLive: Sendable, Equatable {
    case loading
    /// No registration id, or the server does not know it: 链接已失效.
    case missing
    /// No valid session: 登录后进入开局大厅.
    case signedOut
    /// 403: only the buyer manages seats (the server's sentence when it sent one).
    case denied(String?)
    /// The read failed: 席位暂未加载 · 重新加载.
    case failed
    /// This build cannot read lobbies (outside the China market): 此页面暂不可用.
    case unavailable
    case ready(L05SeatsContent)
}

/// The answer to one hand-over by phone.
public enum L05SeatTransferResult: Sendable, Equatable {
    /// The server accepted it.
    case sent
    /// No clear answer: the same form asks again with the same request id (查询结果), never as a new hand-over.
    case unconfirmed
    /// Refused, in the server's words (nil: 转赠失败).
    case failed(String?)
}

/// One opened lobby. The app's adapter wraps the older model; the page reads `l05Live` in its body, so it redraws
/// whenever the model changes (Observation).
@MainActor public protocol L05SeatsLobby: AnyObject {
    var l05Live: L05SeatsLive { get }
    /// The sign-in sheet is open. The page reads the lobby again once it closes.
    var l05SignInShown: Bool { get }
    /// The issued seat link, for the share sheet only. Never into params, a log, a text field or a picture.
    var l05InviteLink: String? { get }
    /// 去起点: `play-session?activityId=…&topicId=…` with plain ids, or nil.
    var l05PlayPage: String? { get }
    /// First read.
    func l05Load()
    /// Pull to refresh: the same read, ending with its answer. The lobby stays on screen meanwhile.
    func l05Refresh() async
    /// Finished reads so far (read in the page's body): the read after a withdrawal tells whether it landed.
    var l05Reads: Int { get }
    /// Back on screen (from another page or the background): seats and own name are read again.
    func l05ReloadOnShow()
    /// Asks the server for a seat link (or asks again for an unclear one, with the same request id).
    func l05Invite()
    /// The seat link went out: while free seats remain the next seat gets its own link.
    func l05InviteShared()
    /// Withdraws a waiting invitation. Only after the player confirmed.
    func l05Cancel(_ invitationID: String)
    /// Hands a seat to a companion by phone. Name and phone go only into this call.
    func l05Transfer(seat: Int, name: String, phone: String) async -> L05SeatTransferResult
    func l05SignIn()
}

@MainActor public protocol L05JourneySeatsData: AnyObject {
    /// Opens the lobby of one registration (canonical digits, checked by the page first); nil when the native page
    /// cannot serve it in this build.
    func l05Lobby(registrationID: String) -> (any L05SeatsLobby)?
    /// The signed-in account (nil for a guest), read in the page's body: a change closes the hand-over form.
    var l05SeatsAccount: String? { get }
}

// MARK: - Params

/// `journey-seats?registrationId=…`: the only key this page reads; canonical positive digits only.
public enum L05SeatsAsk {
    public static let paramKeys = ["registrationId"]

    /// Only the keys this page reads; the hosted root passes these through.
    public static func params(_ raw: [String: String]) -> [String: String] {
        raw.filter { paramKeys.contains($0.key) && L05LandingIDs.plain($0.value) }
    }

    /// The registration id, or nil (the page's 链接已失效).
    public static func registration(_ params: [String: String]) -> String? {
        guard let raw = params["registrationId"], L05LandingIDs.plain(raw) else { return nil }
        return raw
    }

    /// The push for a registration; nil when the id is not plain digits.
    public static func page(registrationID: String) -> String? {
        L05LandingIDs.plain(registrationID) ? "journey-seats?registrationId=" + registrationID : nil
    }
}

// MARK: - One write per tap

/// The page lets an invitation or withdrawal through only while none is on its way, and only once per lobby it
/// was tapped on: a quick second tap sends nothing twice. An unclear invitation asks again with the same request
/// id (查询结果), which is the old screen's retry, never a second invitation.
public struct L05SeatWriteGate: Equatable {
    private var tapped: L05SeatsLive?

    public init() {}

    public mutating func allows(_ live: L05SeatsLive) -> Bool {
        guard case .ready(let content) = live, !content.writing else { return false }
        if let tapped, tapped == live { return false }
        tapped = live
        return true
    }

    /// Every change of the lobby passes here: a write on its way or a fresh answer ends the last tap.
    public mutating func observe(_ live: L05SeatsLive) {
        guard case .ready(let content) = live, !content.writing else {
            tapped = nil
            return
        }
    }
}

/// The hand-over form's own rules (the old sheet's `JourneySeatTransferForm`): 称呼 1–20 characters; a mainland
/// mobile, with +86 / 0086 / spaces / dashes allowed.
public enum L05SeatTransferForm {
    public static func phone(_ raw: String) -> String? {
        var digits = raw.filter { !" -()（）".contains($0) }
        if digits.hasPrefix("+86") { digits.removeFirst(3) }
        else if digits.hasPrefix("0086") { digits.removeFirst(4) }
        else if digits.count == 13, digits.hasPrefix("86") { digits.removeFirst(2) }
        let chars = Array(digits)
        guard chars.count == 11, chars[0] == "1", let second = chars[1].wholeNumberValue, second >= 3,
              chars.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return digits
    }

    public static func nameOK(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= 20
    }
}

// MARK: - Ways in

extension JourneyReportLiveMapping {
    /// 同行席位 in the live report: the lobby of the registration the report's link names, only while the live
    /// lobby can open (`open`); nil leaves the row out.
    static func seatsPage(_ params: [String: String], open: Bool) -> String? {
        guard open, let id = L05SeatsAsk.registration(params) else { return nil }
        return L05SeatsAsk.page(registrationID: id)
    }
}
