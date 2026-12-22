import SwiftUI
import CheinDesign
import CheinRoute

// u3 · 消息 / 通知 (handoff/u3/im-list.md, 12-22) — models, capability switches, device pins and DEBUG samples.

/// Features decided for v1 that have no backend endpoint yet. Off outside DEBUG; the release build hides them.
enum U3ImListCapability {
    #if DEBUG
    /// Search over conversations and notifications (needs a search endpoint).
    static let search = true
    /// The 私信请求 row (needs a message-requests endpoint).
    static let requests = true
    #else
    static let search = false
    static let requests = false
    #endif
}

/// Conversation actions whose endpoints exist on the backend (read, mute, delete) but are not yet part of
/// `L06MessagesData`. The live provider adopts this; until it does, the live list hides these actions instead of faking them.
protocol U3ImListActions: AnyObject {
    func markRead(conversationID: Int) async -> Bool
    func setMuted(conversationID: Int, muted: Bool) async -> Bool
    func delete(conversationID: Int) async -> Bool
}

/// The player's notifications (likes, comments, follows, invitations, reminders, refunds…). Served by the social side;
/// until a provider adopts this, the 通知 title is hidden in release builds.
protocol U3ImListNotices: AnyObject {
    func notices() async -> CheinLoad<[U3ImListNote]>
    func followBack(personID: String) async -> Bool
    func joinTeam(inviteID: String) async -> Bool
}

enum U3ImListTab: Hashable {
    case messages
    case notices
}

struct U3ImListConv: Identifiable {
    let id: String
    var liveID: Int?
    var name: CheinCopy
    /// Bundled asset path; nil draws a grey disc with `initials`.
    var picture: String?
    var initials: String = ""
    var last: CheinCopy
    var time: CheinCopy
    /// Sort key: newer is larger.
    var at: Date
    var unread: Int
    var muted: Bool
    var ended = false
    var route: L06IMListRoute

    func matches(_ needle: String) -> Bool {
        let n = needle.trimmingCharacters(in: .whitespaces).lowercased()
        if n.isEmpty { return true }
        return [name.zh, name.en, last.zh, last.en].contains { $0.lowercased().contains(n) }
    }
}

struct U3ImListNote: Identifiable {
    enum Lead {
        case picture(String, square: Bool)
        case medal(String)
        case letter(String)
        case symbol(String)
    }
    enum Trail: Equatable {
        case none
        case join
        case route
        case followBack
        case thumb(String)
    }

    let id: String
    /// 0 今天 · 1 这周 · 2 更早
    let group: Int
    var unread: Bool
    let lead: Lead
    /// Markdown: the name or place is **bold**.
    let text: CheinCopy
    let sub: CheinCopy
    let trail: Trail
    var route: L06IMListRoute?
    /// 合作邀请: the row opens the invitation detail sheet.
    var invite = false
    /// 组队邀请: the row opens the team invitation sheet.
    var teamInvite = false

    func matches(_ needle: String) -> Bool {
        let n = needle.trimmingCharacters(in: .whitespaces).lowercased()
        if n.isEmpty { return true }
        return [text.zh, text.en, sub.zh, sub.en].contains { $0.replacingOccurrences(of: "**", with: "").lowercased().contains(n) }
    }
}

struct U3ImListRequests {
    var names: CheinCopy
    var count: Int
}

/// Pins live on the device (no pin endpoint): up to three conversation ids, newest pin last.
enum U3ImListPins {
    static let key = "u3.imList.pins"
    static let limit = 3

    static func decode(_ raw: String) -> [String] {
        raw.split(separator: ",").map(String.init).filter { !$0.isEmpty }
    }

    static func encode(_ ids: [String]) -> String {
        ids.prefix(limit).joined(separator: ",")
    }
}

// MARK: - Samples (DEBUG / #Preview / CheinHost only — gated by CheinData.samplesAllowed at the call site)

enum U3ImListSeed {
    static let pins = ["bund", "you", "weekend"]

    private static func day(_ d: Int, _ h: Int, _ m: Int) -> Date { L06IMListClock.at(12, d, h, m) }

    static func conversations() -> [U3ImListConv] {
        [
            U3ImListConv(id: "bund", name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), picture: "club_apply_hero.jpg",
                         last: CheinCopy(zh: "今晚带手电筒", en: "Bring a torch tonight"), time: CheinCopy(zh: "21:20", en: "21:20"),
                         at: day(11, 21, 20), unread: 2, muted: false, route: L06IMListRoute(page: "channel-chat", context: ["id": "c1"])),
            U3ImListConv(id: "street", name: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunters"), picture: "shanghai-slice.jpg",
                         last: CheinCopy(zh: "老周：四行仓库那家关门了，换一家", en: "Lao Zhou: the place at Sihang is closed, let’s switch"),
                         time: CheinCopy(zh: "21:04", en: "21:04"), at: day(11, 21, 4), unread: 2, muted: false,
                         route: L06IMListRoute(page: "channel-chat", context: ["name": "街头寻味猎人"])),
            U3ImListConv(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), picture: "member/memoji-2.webp",
                         last: CheinCopy(zh: "周日的照片发你了", en: "Sent you Sunday’s photos"), time: CheinCopy(zh: "20:58", en: "20:58"),
                         at: day(11, 20, 58), unread: 0, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "you"])),
            U3ImListConv(id: "weekend", name: CheinCopy(zh: "周末小队", en: "Weekend Crew"), picture: "midlife-day.jpg",
                         last: CheinCopy(zh: "周日还去吗", en: "Still on for Sunday?"), time: CheinCopy(zh: "20:31", en: "20:31"),
                         at: day(11, 20, 31), unread: 1, muted: true, route: L06IMListRoute(page: "channel-chat", context: ["name": "周末小队"])),
            U3ImListConv(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), picture: "member/memoji-1.webp",
                         last: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"),
                         at: day(10, 18, 31), unread: 0, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "lin"])),
            U3ImListConv(id: "zhou", name: CheinCopy(zh: "老周", en: "Lao Zhou"), picture: "member/memoji-3.webp",
                         last: CheinCopy(zh: "位置 · 老码头", en: "Location · Old Wharf"), time: CheinCopy(zh: "周日", en: "Sun"),
                         at: day(6, 12, 0), unread: 0, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "host"])),
            U3ImListConv(id: "sys", name: CheinCopy(zh: "城瘾小助手", en: "Chein Helper"), initials: "城瘾",
                         last: CheinCopy(zh: "报名成功 · 外滩夜行", en: "You’re in · Bund Night Walk"), time: CheinCopy(zh: "周日", en: "Sun"),
                         at: day(6, 10, 2), unread: 1, muted: false, route: L06IMListRoute(page: "im-chat", context: ["peer": "sys"])),
            U3ImListConv(id: "ride", name: CheinCopy(zh: "苏州河骑行", en: "Suzhou Creek Ride"), picture: "gameplay/cover-9914401.jpg",
                         last: CheinCopy(zh: "队伍已结束，聊天只读", en: "Team ended · read only"), time: CheinCopy(zh: "12月8日", en: "Dec 8"),
                         at: day(8, 9, 0), unread: 0, muted: false, ended: true,
                         route: L06IMListRoute(page: "channel-chat", context: ["name": "苏州河骑行"], state: "ended"))
        ]
    }

    static let requests = U3ImListRequests(names: CheinCopy(zh: "许言、陈默和另外 1 人", en: "Xu Yan, Chen Mo and 1 other"), count: 3)

    static func notes() -> [U3ImListNote] {
        [
            U3ImListNote(id: "n1", group: 0, unread: true, lead: .picture("member/memoji-1.webp", square: false),
                         text: CheinCopy(zh: "**林野** 邀请你组队", en: "**Lin Ye** invited you to a team"),
                         sub: CheinCopy(zh: "周末小队 · 12 分钟前", en: "Weekend Crew · 12 min ago"), trail: .join, route: L06IMListRoute(page: "my-teams", state: "invite-open"), teamInvite: true),
            U3ImListNote(id: "n2", group: 0, unread: true, lead: .picture("club_apply_hero.jpg", square: true),
                         text: CheinCopy(zh: "**外滩夜行** 今晚 19:30", en: "**Bund Night Walk** tonight 19:30"),
                         sub: CheinCopy(zh: "老码头集合 · 2 小时前", en: "Meet at the Old Wharf · 2 h ago"), trail: .route,
                         route: L06IMListRoute(page: "ticket-detail", context: ["id": "k1"])),
            U3ImListNote(id: "n3", group: 1, unread: false, lead: .picture("member/memoji-2.webp", square: false),
                         text: CheinCopy(zh: "**阿柚** 关注了你", en: "**Ayou** followed you"), sub: CheinCopy(zh: "周五", en: "Fri"),
                         trail: .followBack, route: L06IMListRoute(page: "friend-profile", context: ["person": "you"])),
            U3ImListNote(id: "n4", group: 1, unread: false, lead: .medal("外"),
                         text: CheinCopy(zh: "盖到了 **外滩** 的印章", en: "Collected the **Bund** stamp"), sub: CheinCopy(zh: "周四", en: "Thu"),
                         trail: .thumb("gameplay/cover-9914401.jpg"), route: L06IMListRoute(page: "city-stamp")),
            U3ImListNote(id: "n5", group: 1, unread: false, lead: .picture("member/memoji-3.webp", square: false),
                         text: CheinCopy(zh: "**老周** 评论了你的帖文", en: "**Lao Zhou** commented on your post"),
                         sub: CheinCopy(zh: "「那条弄堂现在还能进吗」 · 周四", en: "“Can you still get into that lane?” · Thu"),
                         trail: .thumb("shanghai-slice.jpg"), route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            U3ImListNote(id: "n6", group: 1, unread: false, lead: .picture("member/memoji-2.webp", square: false),
                         text: CheinCopy(zh: "**阿柚** 赞了你的帖文", en: "**Ayou** liked your post"), sub: CheinCopy(zh: "周四", en: "Thu"),
                         trail: .thumb("club_apply_hero.jpg"), route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            U3ImListNote(id: "n7", group: 1, unread: false, lead: .letter("夜"),
                         text: CheinCopy(zh: "**群主** 在 #闲聊 提到了你", en: "**Host** mentioned you in #chat"),
                         sub: CheinCopy(zh: "外滩夜行俱乐部 · 周三", en: "Bund Night Club · Wed"), trail: .none,
                         route: L06IMListRoute(page: "channel-chat", context: ["id": "c1"])),
            U3ImListNote(id: "n8", group: 1, unread: false, lead: .letter("夜"),
                         text: CheinCopy(zh: "**外滩夜行俱乐部** 通过了你的申请", en: "**Bund Night Club** accepted you"),
                         sub: CheinCopy(zh: "周三", en: "Wed"), trail: .none, route: L06IMListRoute(page: "club-detail", context: ["id": "c1"])),
            U3ImListNote(id: "n9", group: 1, unread: false, lead: .letter("夜"),
                         text: CheinCopy(zh: "**外滩夜行俱乐部** 邀请你合作", en: "**Bund Night Club** invited you to collaborate"),
                         sub: CheinCopy(zh: "外滩夜行 · 周二", en: "Bund Night Walk · Tue"), trail: .none, invite: true),
            U3ImListNote(id: "n10", group: 2, unread: false, lead: .symbol("checkmark"),
                         text: CheinCopy(zh: "退款 **¥39** 已到账", en: "Refund of **¥39** received"),
                         sub: CheinCopy(zh: "高温末日逃生 · 12月9日", en: "Heatwave Escape · Dec 9"), trail: .none, route: L06IMListRoute(page: "order-list")),
            U3ImListNote(id: "n11", group: 2, unread: false, lead: .symbol("storefront"),
                         text: CheinCopy(zh: "**商家入驻** 审核中", en: "**Merchant application** in review"),
                         sub: CheinCopy(zh: "河畔咖啡 · 12月8日", en: "Riverside Café · Dec 8"), trail: .none,
                         route: L06IMListRoute(page: "merchant-intro", state: "applied")),
            U3ImListNote(id: "n12", group: 2, unread: false, lead: .letter("城"),
                         text: CheinCopy(zh: "**城瘾官方** 上新了苏州河胶片计划", en: "**Chein** launched Suzhou Creek Film"),
                         sub: CheinCopy(zh: "12月8日", en: "Dec 8"), trail: .none, route: L06IMListRoute(page: "topic-detail", context: ["topic": "t2"])),
            U3ImListNote(id: "n13", group: 2, unread: false, lead: .symbol("calendar"),
                         text: CheinCopy(zh: "**圣诞颂歌** 12月15日开放报名", en: "**Christmas Carols** opens Dec 15"),
                         sub: CheinCopy(zh: "12月7日", en: "Dec 7"), trail: .none, route: L06IMListRoute(page: "activity-list"))
        ]
    }
}
