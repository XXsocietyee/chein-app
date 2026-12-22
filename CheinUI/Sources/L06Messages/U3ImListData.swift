import SwiftUI
import CheinDesign
import CheinRoute

// u3b · 消息 back to the mini-program layout (handoff/u3b/im-list.md, 12-22) — models, capability switches, provider
// protocols and DEBUG samples. Prototype: proto/pages/zzzzzz-u3/im-list.js.

/// Features decided for v1 whose endpoint is not live on the backend's master yet. Off wherever samples are not allowed; when off the
/// feature is hidden, never greyed out.
enum U3ImListCapability {
    /// The 私信请求 row (draft server PR `im-dm-gate-group-extras`: message requests).
    static var requests: Bool { CheinData.samplesAllowed }
}

/// Conversation actions whose endpoints exist on the backend (read, mute, delete) but are not yet part of
/// `L06MessagesData`. The live provider adopts this; until it does, the live list hides the swipe actions instead of faking them.
@MainActor
public protocol U3ImListActions: AnyObject {
    func markRead(conversationID: Int) async -> Bool
    func setMuted(conversationID: Int, muted: Bool) async -> Bool
    func delete(conversationID: Int) async -> Bool
}

/// Co-operation invitations (merchant side, not an IM endpoint): received ones in 收件箱, sent ones in 发件箱.
/// Until a provider adopts this, the release build shows no invitation rows and no 发件箱 tab.
@MainActor
protocol U3ImListInvites: AnyObject {
    func invitations(sent: Bool) async -> CheinLoad<[U3ImListInvite]>
    func answer(inviteID: String, accept: Bool) async -> Bool
    /// False: the answer cannot reach the server, so 拒绝 / 接受合作 are not offered (never a button that always fails).
    var canAnswer: Bool { get }
}

extension U3ImListInvites {
    var canAnswer: Bool { true }
}

/// The player's notifications (what the old `notifications` page showed). Served by the social side; until a provider
/// adopts this, the release build shows no 通知 tab.
@MainActor
protocol U3ImListNotices: AnyObject {
    func notices() async -> CheinLoad<[U3ImListNote]>
    func followBack(personID: String) async -> Bool
}

// MARK: - Live values (the app adopts these public protocols; the page maps them below, tested in U3LiveListsTests)

/// One notification as the app reads it: a system or merchant conversation (the rows `notifications` shows).
public struct U3ImListLiveNotice: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case system
        case merchant
    }

    public let conversationID: Int
    public let kind: Kind
    /// The account's name; empty uses the kind's name.
    public let name: String
    public let at: Date?
    public let unread: Bool
    /// The person a follow-back goes to; nil hides 回关 (the conversation rows carry none today).
    public let personID: String?

    public init(conversationID: Int, kind: Kind, name: String, at: Date?, unread: Bool, personID: String? = nil) {
        self.conversationID = conversationID
        self.kind = kind
        self.name = name
        self.at = at
        self.unread = unread
        self.personID = personID
    }
}

@MainActor
public protocol U3ImListLiveNotices: AnyObject {
    func liveNotices() async -> CheinLoad<[U3ImListLiveNotice]>
    /// True only with the server's answer.
    func liveFollowBack(personID: String) async -> Bool
}

/// One co-operation invitation as the app reads it (`api/coop/list`).
public struct U3ImListLiveInvite: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        /// Waiting: for my answer when received, for the partner's when sent.
        case waiting
        case accepted
        case declined
        case expired
    }

    public let id: Int
    public let sent: Bool
    public let partner: String
    public let topic: String
    public let topicID: Int?
    public let status: Status
    public let at: Date?
    public let message: String?

    public init(id: Int, sent: Bool, partner: String, topic: String, topicID: Int?, status: Status, at: Date?, message: String?) {
        self.id = id
        self.sent = sent
        self.partner = partner
        self.topic = topic
        self.topicID = topicID
        self.status = status
        self.at = at
        self.message = message
    }
}

@MainActor
public protocol U3ImListLiveInvites: AnyObject {
    func liveInvitations(sent: Bool) async -> CheinLoad<[U3ImListLiveInvite]>
    /// False while the answer cannot be sent; the sheet then shows no 拒绝 / 接受合作.
    var answersInvitations: Bool { get }
    /// True only with the server's answer.
    func answerInvitation(id: Int, accept: Bool) async -> Bool
}

/// The live values as page rows. No sample is ever used here.
enum U3ImListMap {
    static func group(_ at: Date?, now: Date, calendar: Calendar) -> Int {
        guard let at else { return 2 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: at), to: calendar.startOfDay(for: now)).day ?? 99
        if days <= 0 { return 0 }
        return days < 7 ? 1 : 2
    }

    @MainActor static func note(_ live: U3ImListLiveNotice, now: Date, calendar: Calendar = L06IMListClock.calendar) -> U3ImListNote {
        let fallback: CheinCopy = live.kind == .system ? CheinCopy(zh: "城瘾小助手", en: "Chein Helper") : CheinCopy(zh: "商家", en: "Merchant")
        let kindLine: CheinCopy = live.kind == .system ? CheinCopy(zh: "系统通知", en: "System notice") : CheinCopy(zh: "商家消息", en: "Merchant message")
        // `**` is our own mark; a name that contains it would break the bold, so it is taken out.
        let clean = live.name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "**", with: "")
        let name = clean.isEmpty ? fallback : CheinCopy(zh: clean, en: clean)
        let time: CheinCopy? = live.at.map { L06IMListClock.label($0) }
        let sub = time.map { CheinCopy(zh: "\($0.zh) · \(kindLine.zh)", en: "\($0.en) · \(kindLine.en)") } ?? kindLine
        let person = live.personID.flatMap { $0.isEmpty ? nil : $0 }
        return U3ImListNote(id: "im-\(live.conversationID)", group: group(live.at, now: now, calendar: calendar), unread: live.unread,
                            lead: .symbol(live.kind == .system ? "megaphone" : "storefront"),
                            text: CheinCopy(zh: "**\(name.zh)**", en: "**\(name.en)**"), sub: sub,
                            trail: person == nil ? .none : .followBack,
                            route: L06IMListRoute(page: "im-chat", context: ["conversation": String(live.conversationID)]),
                            personID: person)
    }

    @MainActor static func invite(_ live: U3ImListLiveInvite) -> U3ImListInvite {
        let status: U3ImListInvite.Status
        switch live.status {
        case .waiting: status = live.sent ? .awaitingReply : .pending
        case .accepted: status = .accepted
        case .declined: status = .declined
        case .expired: status = .expired
        }
        let partner = live.partner.trimmingCharacters(in: .whitespacesAndNewlines)
        let topic = live.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = live.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return U3ImListInvite(id: String(live.id), sent: live.sent,
                              partner: partner.isEmpty ? CheinCopy(zh: "合作方", en: "Partner") : CheinCopy(zh: partner, en: partner),
                              topic: topic.isEmpty ? CheinCopy(zh: "主题", en: "Theme") : CheinCopy(zh: topic, en: topic),
                              topicID: live.topicID.map(String.init) ?? "", status: status,
                              time: live.at.map { L06IMListClock.label($0) } ?? CheinCopy(zh: "", en: ""),
                              message: note.isEmpty ? nil : CheinCopy(zh: note, en: note), picture: nil)
    }

    @MainActor static func load<A: Sendable, B: Sendable>(_ value: CheinLoad<[A]>, _ map: ([A]) -> [B]) -> CheinLoad<[B]> {
        switch value {
        case .loading: return .loading
        case .empty: return .empty
        case .failed(let message): return .failed(message: message)
        case .loaded(let rows):
            let mapped = map(rows)
            return mapped.isEmpty ? .empty : .loaded(mapped)
        }
    }
}

/// The page's `U3ImListNotices` over the app's live values.
@MainActor
final class U3ImListNoticesBridge: U3ImListNotices {
    let live: any U3ImListLiveNotices
    init(_ live: any U3ImListLiveNotices) { self.live = live }

    func notices() async -> CheinLoad<[U3ImListNote]> {
        let read = await live.liveNotices()
        let now = L06IMListClock.now()
        return U3ImListMap.load(read) { $0.map { U3ImListMap.note($0, now: now) } }
    }

    func followBack(personID: String) async -> Bool { await live.liveFollowBack(personID: personID) }
}

/// The page's `U3ImListInvites` over the app's live values.
@MainActor
final class U3ImListInvitesBridge: U3ImListInvites {
    let live: any U3ImListLiveInvites
    init(_ live: any U3ImListLiveInvites) { self.live = live }

    var canAnswer: Bool { live.answersInvitations }

    func invitations(sent: Bool) async -> CheinLoad<[U3ImListInvite]> {
        let read = await live.liveInvitations(sent: sent)
        return U3ImListMap.load(read) { $0.map(U3ImListMap.invite) }
    }

    func answer(inviteID: String, accept: Bool) async -> Bool {
        guard live.answersInvitations, let id = Int(inviteID), id > 0 else { return false }
        return await live.answerInvitation(id: id, accept: accept)
    }
}

/// 收件箱 / 发件箱 / 通知, in this order.
enum U3ImListTab: Hashable {
    case inbox
    case sent
    case notices
}

struct U3ImListConv: Identifiable {
    let id: String
    var liveID: Int?
    var name: CheinCopy
    /// Bundled asset path; nil draws a disc with `initials` (grey, or white for an official account).
    var picture: String?
    /// A live person's picture (already checked by the app); the letter shows until it loads and when it fails.
    var avatar: URL? = nil
    var initials: String = ""
    /// 官方 label (城瘾小助手 and other official accounts).
    var official = false
    var last: CheinCopy
    var time: CheinCopy
    /// Sort key: newer is larger.
    var at: Date
    var unread: Int
    var muted: Bool
    var route: L06IMListRoute
    /// 移除 is offered (live: only where Core's menu has hide). No swipe that always fails.
    var canRemove = true
}

/// A co-operation invitation, received (收件箱) or sent (发件箱).
struct U3ImListInvite: Identifiable {
    enum Status: Equatable {
        /// Received, waiting for my answer.
        case pending
        /// Sent, waiting for the partner.
        case awaitingReply
        case accepted
        case declined
        case expired

        var label: CheinCopy {
            switch self {
            case .pending: CheinCopy(zh: "待确认", en: "Pending")
            case .awaitingReply: CheinCopy(zh: "待回复", en: "Awaiting reply")
            case .accepted: CheinCopy(zh: "已接受", en: "Accepted")
            case .declined: CheinCopy(zh: "已拒绝", en: "Declined")
            case .expired: CheinCopy(zh: "已过期", en: "Expired")
            }
        }
    }

    let id: String
    let sent: Bool
    let partner: CheinCopy
    let topic: CheinCopy
    let topicID: String
    var status: Status
    let time: CheinCopy
    var message: CheinCopy?
    /// Bundled cover for the sheet; nil draws no picture.
    var picture: String?
}

struct U3ImListNote: Identifiable {
    enum Lead {
        case picture(String)
        /// A person without a photo: grey circle with a white letter.
        case letter(String)
        /// A system notice: SF Symbol on a dark circle.
        case symbol(String)
    }
    enum Trail: Equatable {
        case none
        case followBack
        case thumb(String)
    }

    let id: String
    /// 0 今天 · 1 这周 · 2 更早
    let group: Int
    var unread: Bool
    let lead: Lead
    /// The name is wrapped in `**` and drawn bold. Never parsed as Markdown: names come from other people.
    let text: CheinCopy
    let sub: CheinCopy
    let trail: Trail
    var route: L06IMListRoute?
    /// 组队邀请: the row opens the team invitation.
    var teamInvite = false
    /// The person a follow-back goes to. Without one the 回关 button is hidden.
    var personID: String?
}

struct U3ImListRequests {
    var names: CheinCopy
    var count: Int
}

// MARK: - Samples (DEBUG / #Preview / CheinHost only — gated by CheinData.samplesAllowed at the call site)

enum U3ImListSeed {
    private static func day(_ d: Int, _ h: Int, _ m: Int) -> Date { L06IMListClock.at(12, d, h, m) }

    static func conversations() -> [U3ImListConv] {
        [
            U3ImListConv(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), picture: "member/memoji-2.webp",
                         last: CheinCopy(zh: "这是路线，四个镜头点都标好了", en: "Here’s the route, all four photo spots marked"),
                         time: CheinCopy(zh: "21:04", en: "21:04"), at: day(21, 21, 4), unread: 2, muted: false,
                         route: L06IMListRoute(page: "im-chat", context: ["peer": "you"])),
            U3ImListConv(id: "bund", name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), picture: "club_apply_hero.jpg",
                         last: CheinCopy(zh: "老周：19:30 老码头集合", en: "Lao Zhou: meet 19:30 at the Old Wharf"),
                         time: CheinCopy(zh: "20:40", en: "20:40"), at: day(21, 20, 40), unread: 5, muted: false,
                         route: L06IMListRoute(page: "channel-chat", context: ["id": "c1"])),
            U3ImListConv(id: "sys", name: CheinCopy(zh: "城瘾小助手", en: "Chein Helper"), initials: "城瘾", official: true,
                         last: CheinCopy(zh: "报名成功 · 外滩夜行", en: "You’re in · Bund Night Walk"), time: CheinCopy(zh: "周日", en: "Sun"),
                         at: day(20, 10, 2), unread: 1, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "sys"])),
            U3ImListConv(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), picture: "member/memoji-1.webp",
                         last: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "周六", en: "Sat"),
                         at: day(19, 18, 31), unread: 4, muted: true, route: L06IMListRoute(page: "im-chat", context: ["peer": "lin"])),
            U3ImListConv(id: "zhou", name: CheinCopy(zh: "老周", en: "Lao Zhou"), picture: "member/memoji-3.webp",
                         last: CheinCopy(zh: "[位置] 老码头", en: "[Location] Old Wharf"), time: CheinCopy(zh: "周五", en: "Fri"),
                         at: day(18, 12, 0), unread: 0, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "host"])),
            U3ImListConv(id: "momo", name: CheinCopy(zh: "墨墨", en: "Momo"), initials: "墨",
                         last: CheinCopy(zh: "好的，周六见", en: "OK, see you Saturday"), time: CheinCopy(zh: "12月12日", en: "Dec 12"),
                         at: day(12, 9, 0), unread: 0, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "momo"])),
            U3ImListConv(id: "ride", name: CheinCopy(zh: "苏州河骑行", en: "Suzhou Creek Ride"), picture: "gameplay/cover-9914401.jpg",
                         last: CheinCopy(zh: "队伍已结束，聊天只读", en: "Team ended · read only"), time: CheinCopy(zh: "12月8日", en: "Dec 8"),
                         at: day(8, 9, 0), unread: 0, muted: false,
                         route: L06IMListRoute(page: "channel-chat", context: ["name": "苏州河骑行"], state: "ended"))
        ]
    }

    static let requests = U3ImListRequests(names: CheinCopy(zh: "许言、陈默和另外 1 人", en: "Xu Yan, Chen Mo and 1 other"), count: 3)

    static func received() -> [U3ImListInvite] {
        [
            U3ImListInvite(id: "u3iv1", sent: false, partner: CheinCopy(zh: "弄堂咖啡", en: "Lane Café"),
                           topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film"), topicID: "t2", status: .pending,
                           time: CheinCopy(zh: "昨天", en: "Yesterday"),
                           message: CheinCopy(zh: "想请你做第 2 站的店，一起把这条线跑起来。", en: "We’d like your shop as stop 2 on this route."),
                           picture: "gameplay/cover-9914401.jpg")
        ]
    }

    static func sent() -> [U3ImListInvite] {
        [
            U3ImListInvite(id: "u3iv2", sent: true, partner: CheinCopy(zh: "夜航书店", en: "Night Ferry Books"),
                           topic: CheinCopy(zh: "老建筑年份线索", en: "Old Building Dates"), topicID: "t1", status: .awaitingReply,
                           time: CheinCopy(zh: "12月18日", en: "Dec 18"), picture: "shanghai-slice.jpg"),
            U3ImListInvite(id: "u3iv3", sent: true, partner: CheinCopy(zh: "弄堂咖啡", en: "Lane Café"),
                           topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film"), topicID: "t2", status: .accepted,
                           time: CheinCopy(zh: "12月9日", en: "Dec 9"), picture: "gameplay/cover-9914401.jpg"),
            U3ImListInvite(id: "u3iv4", sent: true, partner: CheinCopy(zh: "寻味城市小队", en: "City Taste Crew"),
                           topic: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunters"), topicID: "t1", status: .declined,
                           time: CheinCopy(zh: "11月30日", en: "Nov 30"), picture: "shanghai-slice.jpg"),
            U3ImListInvite(id: "u3iv5", sent: true, partner: CheinCopy(zh: "河畔咖啡", en: "Riverside Café"),
                           topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), topicID: "t1", status: .expired,
                           time: CheinCopy(zh: "11月12日", en: "Nov 12"), picture: "club_apply_hero.jpg")
        ]
    }

    static func notes() -> [U3ImListNote] {
        [
            U3ImListNote(id: "n1", group: 0, unread: true, lead: .picture("member/memoji-1.webp"),
                         text: CheinCopy(zh: "**林野** 报名了外滩夜行", en: "**Lin Ye** joined Bund Night Walk"),
                         sub: CheinCopy(zh: "18:20", en: "18:20"), trail: .thumb("club_apply_hero.jpg"),
                         route: L06IMListRoute(page: "activity-detail", context: ["id": "a1"])),
            U3ImListNote(id: "n2", group: 0, unread: true, lead: .picture("member/memoji-2.webp"),
                         text: CheinCopy(zh: "**阿柚** 和另外 3 人赞了你的照片", en: "**Ayou** and 3 others liked your photo"),
                         sub: CheinCopy(zh: "16:02", en: "16:02"), trail: .thumb("gameplay/cover-9914401.jpg"),
                         route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            U3ImListNote(id: "n3", group: 0, unread: false, lead: .letter("墨"),
                         text: CheinCopy(zh: "**墨墨** 关注了你", en: "**Momo** followed you"), sub: CheinCopy(zh: "11:30", en: "11:30"),
                         trail: .followBack, route: L06IMListRoute(page: "friend-profile", context: ["person": "momo"]), personID: "momo"),
            U3ImListNote(id: "n4", group: 1, unread: false, lead: .symbol("ticket"),
                         text: CheinCopy(zh: "**退款已到账** ¥48", en: "**Refund received** ¥48"),
                         sub: CheinCopy(zh: "周五 · 外滩夜行", en: "Fri · Bund Night Walk"), trail: .none, route: L06IMListRoute(page: "order-list")),
            U3ImListNote(id: "n5", group: 1, unread: false, lead: .picture("member/memoji-3.webp"),
                         text: CheinCopy(zh: "**老周** 回复了你：雨天也走", en: "**Lao Zhou** replied: we go even if it rains"),
                         sub: CheinCopy(zh: "周四", en: "Thu"), trail: .thumb("fe-night.jpg"),
                         route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            U3ImListNote(id: "n6", group: 2, unread: false, lead: .letter("林"),
                         text: CheinCopy(zh: "**林夏** 邀请你加入三队 · 苏河", en: "**Lin Xia** invited you to Team 3 · Suzhou Creek"),
                         sub: CheinCopy(zh: "12月10日", en: "Dec 10"), trail: .none,
                         route: L06IMListRoute(page: "my-teams", state: "invite-open"), teamInvite: true),
            U3ImListNote(id: "n7", group: 2, unread: false, lead: .letter("夜"),
                         text: CheinCopy(zh: "**外滩夜行俱乐部** 通过了你的加入申请", en: "**Bund Night Club** accepted you"),
                         sub: CheinCopy(zh: "12月9日", en: "Dec 9"), trail: .none, route: L06IMListRoute(page: "club-detail", context: ["id": "c1"])),
            U3ImListNote(id: "n8", group: 2, unread: false, lead: .symbol("storefront"),
                         text: CheinCopy(zh: "**商家入驻** 审核中", en: "**Merchant application** in review"),
                         sub: CheinCopy(zh: "12月8日 · 河畔咖啡", en: "Dec 8 · Riverside Café"), trail: .none,
                         route: L06IMListRoute(page: "merchant-intro", state: "applied")),
            U3ImListNote(id: "n9", group: 2, unread: false, lead: .letter("城"),
                         text: CheinCopy(zh: "**城瘾官方** 上新了苏州河胶片计划", en: "**Chein** launched Suzhou Creek Film"),
                         sub: CheinCopy(zh: "12月8日", en: "Dec 8"), trail: .thumb("midlife-day.jpg"),
                         route: L06IMListRoute(page: "topic-detail", context: ["topic": "t2"]))
        ]
    }
}
