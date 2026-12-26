import Foundation
import CheinRoute

// Live data for journey-landing (the page an invitation, gift or seat link opens).
//
// The app registers `L05JourneyInviteData` (App/CheinDataL05JourneyInviteLive.swift), a thin adapter around the
// older landing model: the same reads, the same claim calls, in the same order, with the same guards. A link's code
// never comes into this lane: the app keeps it in a one-time hand-over slot (`L05HandOver`) and gives the page an
// opened landing (`L05InviteLanding`) that shows only what the server answered. Nothing here is a Core type.

/// What kind of link opened the landing.
public enum L05LandingKind: String, Sendable, Equatable {
    /// `k=r`: a friend's invitation to a route.
    case referral
    /// `k=g`: a gifted run.
    case gift
    /// `k=s`: a companion seat in a friend's run.
    case seat
}

/// One rule under a play mode (`.§rule`): on or off, or a team count.
public struct L05LandingRule: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, Equatable { case hint, progress, score, team }
    public var kind: Kind
    public var on: Bool
    /// `3/5` for the team row; nil for the other rows.
    public var count: String?
    /// Who shares the hints, the progress or the score; nil for the team row.
    public enum Scope: String, Sendable, Equatable { case member, team, world }
    public var scope: Scope?
    public var id: String { kind.rawValue }

    public init(kind: Kind, on: Bool, count: String? = nil, scope: Scope? = nil) {
        self.kind = kind
        self.on = on
        self.count = count
        self.scope = scope
    }
}

/// One mode tile (`.§mtile`), as the server's `choices` read sends it.
public struct L05LandingMode: Sendable, Equatable, Identifiable {
    public enum Name: String, Sendable, Equatable { case together, compete, solo }
    public enum Note: String, Sendable, Equatable { case teamScore, rankAfter }
    public var key: String
    public var name: Name
    public var note: Note?
    /// The server's reason when the mode is not available (shown on the tile).
    public var reason: String?
    public var available: Bool
    public var rules: [L05LandingRule]
    public var id: String { key }

    public init(key: String, name: Name, note: Note?, reason: String?, available: Bool, rules: [L05LandingRule]) {
        self.key = key
        self.name = name
        self.note = note
        self.reason = reason
        self.available = available
        self.rules = rules
    }
}

/// A row of the facts group. Only what the server sent.
public enum L05LandingFact: Sendable, Equatable {
    /// 邀请 · `<time>` 前有效 (China time, formatted by the app).
    case inviteValid(String)
    /// 报名 · 已关闭.
    case signupClosed
    /// 领取 · `<time>` 前领取.
    case claimBy(String)
    /// 席位 · 第 N 席.
    case seat(String)
}

/// Where 去看看 leads: the referral's or gift's own activity or topic (canonical digits).
public struct L05LandingTarget: Sendable, Equatable {
    public var isActivity: Bool
    public var id: String

    public init(isActivity: Bool, id: String) {
        self.isActivity = isActivity
        self.id = id
    }
}

/// The bottom button, as the older model decides it.
public enum L05LandingPrimary: String, Sendable, Equatable {
    /// 去看看: opens `target`.
    case view
    /// 领取礼物.
    case claimGift
    /// 领取同行席位.
    case claimSeat
    /// 查询领取结果: the last claim got no clear answer; the same request is read again.
    case checkResult
    /// 自己购买: opens the link's activity or topic (only while purchases are open).
    case buyOwn
    /// 进入本局: opens play with the link's activity or topic id.
    case enterRun
}

public struct L05LandingContent: Sendable, Equatable {
    public var kind: L05LandingKind
    public var inviterName: String?
    /// `https://` only; nil draws the inviter's letter.
    public var inviterAvatar: String?
    /// The route, topic or product name (the pill under the inviter).
    public var title: String?
    public var facts: [L05LandingFact]
    public var modes: [L05LandingMode]
    public var activeMode: String?
    public var primary: L05LandingPrimary?
    /// A claim is on its way: the button is busy and takes no tap.
    public var busy: Bool
    /// The server confirmed the claim.
    public var claimed: Bool
    /// The seat number the server gave (after a seat claim).
    public var seatNo: String?
    /// The red line above the button: the server's refusal, or 结果还没确认，请稍后查询 (`unconfirmed`).
    public var actionError: String?
    /// The last claim got no clear answer (network, `fail`, 5xx): the button reads the same claim again.
    public var unconfirmed: Bool
    public var target: L05LandingTarget?
    /// The link's own ids (canonical digits), for 自己购买 and 进入本局.
    public var activityID: String?
    public var topicID: String?
    /// A signed-in account is present. Without one a claim asks to sign in first.
    public var signedIn: Bool

    public init(kind: L05LandingKind, inviterName: String? = nil, inviterAvatar: String? = nil, title: String? = nil,
                facts: [L05LandingFact] = [], modes: [L05LandingMode] = [], activeMode: String? = nil,
                primary: L05LandingPrimary? = nil, busy: Bool = false, claimed: Bool = false, seatNo: String? = nil,
                actionError: String? = nil, unconfirmed: Bool = false, target: L05LandingTarget? = nil,
                activityID: String? = nil, topicID: String? = nil, signedIn: Bool = true) {
        self.kind = kind
        self.inviterName = inviterName
        self.inviterAvatar = inviterAvatar
        self.title = title
        self.facts = facts
        self.modes = modes
        self.activeMode = activeMode
        self.primary = primary
        self.busy = busy
        self.claimed = claimed
        self.seatNo = seatNo
        self.actionError = actionError
        self.unconfirmed = unconfirmed
        self.target = target
        self.activityID = activityID
        self.topicID = topicID
        self.signedIn = signedIn
    }

    /// The primary is a claim (or the re-read of one).
    public var primaryIsClaim: Bool {
        primary == .claimGift || primary == .claimSeat || primary == .checkResult
    }
}

/// The landing as the page draws it.
public enum L05LandingLive: Sendable, Equatable {
    case loading
    /// No usable link (none handed over, or the server says the seat code is unknown): 链接已失效.
    case missing
    /// The read failed or got no clear answer: 链接暂未读取 · 重试.
    case failed
    /// The invitation or gift has expired: 邀请已过期.
    case expired
    /// The gift was claimed already: 礼物已被领取.
    case giftClaimed
    /// Any other closed state, in the server's own short sentence (revoked, unavailable, invalid).
    case closed(String)
    case ready(L05LandingContent)
}

/// One opened landing. The app's adapter wraps the older model; the page reads `l05Live` in its body, so it
/// redraws whenever the model changes (Observation).
@MainActor public protocol L05InviteLanding: AnyObject {
    var l05Live: L05LandingLive { get }
    /// The sign-in sheet is open. The page reads the landing again once it closes (as the old screen did).
    var l05SignInShown: Bool { get }
    /// Reads the landing (again).
    func l05Load()
    /// Switches the rules shown under the tiles. Writes nothing.
    func l05SelectMode(_ key: String)
    /// Claim, or read the last claim's result again. Only from the player's tap on the bottom button.
    func l05Claim()
    /// Opens sign-in with the landing's reason (登录后领取席位 / 登录后领取礼物). It claims nothing afterwards.
    func l05SignIn()
}

@MainActor public protocol L05JourneyInviteData: AnyObject {
    /// Takes the landing a link handed over and opens it. One time: a second call answers nil, and so does a call
    /// from another account than the one the link arrived in.
    func l05TakeLanding() -> (any L05InviteLanding)?
    /// Counts the links handed over so far (read in the page's body, Observation). A link that arrives while the
    /// landing is already on screen does not stack a second page: the open page takes the new one and reads it.
    var l05HandOvers: Int { get }
}

// MARK: - Hand-over slot

/// A one-time slot for a link's values, bound to the account it arrived in. The app fills it when a link opens a
/// page and the page takes it once when it opens. Taking empties it; another account, or a sign-out
/// (`clear()`), empties it too. Values never go into a page's path or params, and nothing here logs them.
public struct L05HandOver<Value> {
    private var held: (owner: String, value: Value)?

    public init() {}

    /// Keeps `value` for `owner` (an account id, or a fixed key for a guest). A newer link replaces an older one.
    public mutating func put(_ value: Value, owner: String) {
        held = (owner, value)
    }

    /// The value, once, and only for the owner it was put for. Always empties the slot.
    public mutating func take(owner: String) -> Value? {
        defer { held = nil }
        guard let held, held.owner == owner else { return nil }
        return held.value
    }

    /// Whether a value waits for `owner`. Reads nothing out.
    public func holds(owner: String) -> Bool {
        held?.owner == owner
    }

    /// Sign-out, account switch: the slot is emptied.
    public mutating func clear() {
        held = nil
    }

    /// A guest signs in on this phone (or the session is restored after the link arrived): what waits for `from`
    /// now waits for `to`. Anything held for another owner is dropped.
    public mutating func pass(from: String, to: String) {
        guard let held else { return }
        self.held = held.owner == from ? (to, held.value) : nil
    }

    public var isEmpty: Bool { held == nil }
}

// MARK: - One claim per tap

/// The page lets a claim tap through only when no claim is on its way and the landing changed since the last tap
/// (the answer arrived, or a sign-in re-read it). A quick second tap therefore claims nothing twice; an unclear
/// answer becomes 查询领取结果, which reads the same claim again before anything new is tried.
public struct L05ClaimGate: Equatable {
    private var tapped: L05LandingLive?

    public init() {}

    /// True when this tap may reach the adapter; it then remembers the landing it was made on.
    public mutating func allows(_ live: L05LandingLive) -> Bool {
        guard case .ready(let content) = live, content.primaryIsClaim, !content.busy, !content.claimed else { return false }
        if let tapped, tapped == live { return false }
        tapped = live
        return true
    }

    /// Every change of the landing passes here. A claim on its way or a fresh read ends the last tap, so the same
    /// unclear answer twice in a row still offers 查询领取结果 again.
    public mutating func observe(_ live: L05LandingLive) {
        guard case .ready(let content) = live, !content.busy else {
            tapped = nil
            return
        }
    }
}
