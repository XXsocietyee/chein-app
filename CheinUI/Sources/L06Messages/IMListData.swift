import SwiftUI
import CheinDesign
import CheinRoute

/// Data for the one continuous 消息 list (proto/pages/channel/zz-messages.js, owner decision 12-12:
/// "one 消息 list, no tabs; inbox and outbox together").
/// DMs, system notices, interactions, invitations received and everything you sent, newest first.

enum L06IMListKind {
    case conv
    case note
    case invite
    case outvite
    case sent
}

enum L06IMListDelivery {
    case sending
    case delivered
    case read
    case pending
    case failed
    case recalled

    var label: CheinCopy {
        switch self {
        case .sending: CheinCopy(zh: "发送中", en: "Sending")
        case .delivered: CheinCopy(zh: "已送达", en: "Delivered")
        case .read: CheinCopy(zh: "已读", en: "Read")
        case .pending: CheinCopy(zh: "待接受", en: "Awaiting reply")
        case .failed: CheinCopy(zh: "发送失败", en: "Not sent")
        case .recalled: CheinCopy(zh: "已撤回", en: "Withdrawn")
        }
    }

    var tone: L06IMListTone {
        switch self {
        case .pending: .wait
        case .failed: .no
        default: .neutral
        }
    }
}

/// `channel-tag` tones in the prototype: wait (orange), ok (green), no (red); neutral is `msgx-st`.
enum L06IMListTone {
    case neutral
    case wait
    case ok
    case no
    /// `.channel-tag` default: 官方.
    case official

    var ink: Color {
        switch self {
        case .neutral: CheinColor.textSecondary
        case .official: CheinColor.accent
        case .wait: CheinColor.exploreQueue
        case .ok: CheinColor.success
        case .no: CheinColor.destructive
        }
    }

    var fill: Color {
        switch self {
        case .neutral: CheinColor.secondaryFill
        case .official: CheinColor.accent.opacity(0.18)
        case .wait: CheinColor.warning.opacity(0.16)
        case .ok: CheinColor.success.opacity(0.18)
        case .no: CheinColor.destructive.opacity(0.18)
        }
    }
}

enum L06IMListFace {
    case person(String)
    case symbol(String, Color)
    case letter(String, Color)
}

/// The small kind badge (`msgx-kb`) on the avatar's lower-right corner.
struct L06IMListKindBadge {
    let symbol: String
    let tint: Color
}

struct L06IMListRoute {
    let page: String
    var context: [String: String]? = nil
    var state: String = "normal"
}

struct L06IMListInvite {
    let topic: CheinCopy
    let topicID: String
    let message: CheinCopy?
    let date: CheinCopy
    var status: CheinCopy
    var tone: L06IMListTone
}

struct L06IMListSentSheet {
    let title: CheinCopy
    let message: CheinCopy
}

struct L06IMListItem: Identifiable {
    let id: String
    let kind: L06IMListKind
    var at: Date
    let title: CheinCopy
    /// The second line; nil = none (the title sits centred on the avatar).
    var preview: CheinCopy?
    /// Live rows: the last message, resolved against the block list when drawn (`resolved(blocked:)`).
    var line: L06LiveLine? = nil
    let face: L06IMListFace
    var kindBadge: L06IMListKindBadge? = nil
    var unread: Int = 0
    var muted: Bool = false
    var official: Bool = false
    var system: Bool = false
    var interaction: Bool = false
    var mineLast: Bool = false
    var lastRead: Bool = false
    var person: String = ""
    var route: L06IMListRoute? = nil
    var invite: L06IMListInvite? = nil
    var delivery: L06IMListDelivery? = nil
    var sheet: L06IMListSentSheet? = nil
    /// A message request from a stranger (stranger-DM gate): shown under 消息请求 until accepted.
    var request: Bool = false

    var isSent: Bool { kind == .sent || kind == .outvite }

    /// This row with its line for the current block list. Rows without a live line stay as they are.
    func resolved(blocked: Set<Int>) -> L06IMListItem {
        guard let line else { return self }
        var next = self
        next.preview = line.copy(blocked: blocked).map(L06IMListPreviewText.shown)
        return next
    }

    func matches(_ needle: String) -> Bool {
        if needle.isEmpty { return true }
        let haystack = [title.zh, title.en, preview?.zh ?? "", preview?.en ?? "", invite?.topic.zh ?? "", invite?.topic.en ?? ""]
        return haystack.contains { $0.lowercased().contains(needle) }
    }
}

/// The live second line as the player reads it. The server's text filter stores `x<y` as `x&lt;y`, so the line is
/// decoded once, as the mini-program's list does (`utils/display-text.js`: the five entities only, single pass).
/// The server's own route line (ImServiceImpl `projectRouteMessage`: 路线已不可用, no marker) gets its English form.
enum L06IMListPreviewText {
    static let routeGone = "路线已不可用"
    static let routeGoneEnglish = "Route no longer available"

    static func shown(_ copy: CheinCopy) -> CheinCopy {
        var en: String = decoded(copy.en)
        if en == routeGone {
            en = routeGoneEnglish
        } else if en == "You: " + routeGone {
            en = "You: " + routeGoneEnglish
        }
        return CheinCopy(zh: decoded(copy.zh), en: en)
    }

    private static let entities: [String: String] = [
        "&lt;": "<", "&gt;": ">", "&amp;": "&", "&quot;": "\"", "&#39;": "'"
    ]
    private static let numeric: [Int: String] = [60: "<", 62: ">", 38: "&", 34: "\"", 39: "'"]

    /// `&amp;lt;` becomes `&lt;`, never `<`; unknown entities, a missing `;` and other letter cases stay as sent.
    static func decoded(_ value: String) -> String {
        guard value.contains("&") else { return value }
        var result: String = ""
        var rest: Substring = Substring(value)
        while let amp = rest.firstIndex(of: "&") {
            result += rest[rest.startIndex..<amp]
            let tail: Substring = rest[amp...]
            if let semi = tail.prefix(10).firstIndex(of: ";"), let plain = plainText(String(tail[amp...semi])) {
                result += plain
                rest = tail[tail.index(after: semi)...]
            } else {
                result += "&"
                rest = tail.dropFirst()
            }
        }
        result += rest
        return result
    }

    private static func plainText(_ token: String) -> String? {
        if let named = entities[token] { return named }
        guard token.hasPrefix("&#"), token.count > 3 else { return nil }
        let body: Substring = token.dropFirst(2).dropLast()
        let code: Int?
        if body.first == "x" || body.first == "X" {
            let digits: Substring = body.dropFirst()
            code = digits.isEmpty ? nil : Int(digits, radix: 16)
        } else {
            code = body.allSatisfy(\.isNumber) ? Int(body) : nil
        }
        guard let code else { return nil }
        return numeric[code]
    }
}

/// Fixtures are pinned to Fri 2026-12-11 21:30, Shanghai; the clock then runs from launch, like the prototype's `now()`.
/// Live labels are in the phone's zone (`CheinZone.player`); the pinned sample clock stays in Shanghai.
enum L06IMListClock {
    static let zone: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone.current
    static let launch = Date()
    static let pinned: Date = L06IMListClock.at(12, 11, 21, 30)

    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal
    }

    static func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        let cal = calendar
        let parts = DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)
        return cal.date(from: parts) ?? Date()
    }

    static func minutesAgo(_ minutes: Double) -> Date {
        return pinned.addingTimeInterval(-minutes * 60)
    }

    /// Set once live data is on screen: labels are then relative to the real clock, not the fixture day.
    @MainActor static var live = false

    @MainActor static func now() -> Date {
        if live { return Date() }
        return pinned.addingTimeInterval(Date().timeIntervalSince(launch))
    }

    /// The zone labels are shown in: the phone's for live data, Shanghai for the pinned samples.
    @MainActor static var displayZone: TimeZone { live ? CheinZone.player : zone }

    /// The prototype's `tl()`: 刚刚 / N 分钟前 / HH:mm / 昨天 / 周X / M月D日.
    /// A message is something that happened to the player, so live labels and their days follow the phone's zone.
    @MainActor static func label(_ date: Date) -> CheinCopy {
        label(date, now: now(), zone: displayZone)
    }

    static func label(_ date: Date, now current: Date, zone: TimeZone) -> CheinCopy {
        let diff = current.timeIntervalSince(date)
        if diff < 60 { return CheinCopy(zh: "刚刚", en: "Just now") }
        if diff < 3600 {
            let minutes = max(1, Int((diff / 60).rounded()))
            return CheinCopy(zh: "\(minutes) 分钟前", en: "\(minutes) min ago")
        }
        let cal = CheinZone.calendar(zone)
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: current)).day ?? 0
        let parts = cal.dateComponents([.month, .day, .hour, .minute, .weekday], from: date)
        if days <= 0 {
            let clock = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
            return CheinCopy(zh: clock, en: clock)
        }
        if days == 1 { return CheinCopy(zh: "昨天", en: "Yesterday") }
        if days < 7 {
            let index = min(6, max(0, (parts.weekday ?? 1) - 1))
            let zh = ["日", "一", "二", "三", "四", "五", "六"][index]
            let en = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][index]
            return CheinCopy(zh: "周\(zh)", en: en)
        }
        let month = min(12, max(1, parts.month ?? 1))
        let day = parts.day ?? 1
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月\(day)日", en: "\(months[month - 1]) \(day)")
    }
}

enum L06IMListSeed {
    static func items() -> [L06IMListItem] {
        return conversations() + requests() + notices() + invitations() + sent()
    }

    /// Stranger-DM gate: one text-only first message each, waiting under 消息请求.
    private static func requests() -> [L06IMListItem] {
        return [
            L06IMListItem(id: "r:lu", kind: .conv, at: L06IMListClock.at(12, 11, 19, 12), title: CheinCopy(zh: "鹿鸣", en: "Lu Ming"), preview: CheinCopy(zh: "你好！看到你在外滩夜行的打卡，想问下第三站怎么走？", en: "Hi! Saw your Bund Night Walk check-in. How do I get to stop 3?"), face: .letter("鹿", CheinColor.swipeMute), unread: 1, person: "鹿鸣", route: L06IMListRoute(page: "im-chat", context: ["peer": "鹿鸣", "request": "1", "name": "鹿鸣", "text": "你好！看到你在外滩夜行的打卡，想问下第三站怎么走？", "time": "今天 19:12"]), request: true),
            L06IMListItem(id: "r:sam", kind: .conv, at: L06IMListClock.at(12, 9, 14, 40), title: CheinCopy(zh: "Sam", en: "Sam"), preview: CheinCopy(zh: "周末有人一起跑苏州河胶片计划吗？", en: "Anyone up for the Suzhou Creek Film Project this weekend?"), face: .letter("S", CheinColor.swipePin), unread: 1, person: "Sam", route: L06IMListRoute(page: "im-chat", context: ["peer": "Sam", "request": "1", "name": "Sam", "text": "周末有人一起跑苏州河胶片计划吗？", "time": "12月9日 14:40"]), request: true)
        ]
    }

    /// CH.convs kind 'im' (proto/pages/channel/_shared.js) with CONV_AT last-activity times.
    private static func conversations() -> [L06IMListItem] {
        return [
            L06IMListItem(id: "c:sys", kind: .conv, at: L06IMListClock.at(12, 11, 10, 2), title: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), preview: CheinCopy(zh: "[系统卡片] 报名成功", en: "[System card] You're in"), face: .symbol("bell", CheinColor.secondaryFill), unread: 2, person: "sys", route: L06IMListRoute(page: "im-chat", context: ["peer": "sys"])),
            L06IMListItem(id: "c:you", kind: .conv, at: L06IMListClock.at(12, 11, 21, 4), title: L06People.name("you"), preview: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Sihang Warehouse"), face: .person("you"), unread: 2, person: "you", route: L06IMListRoute(page: "im-chat", context: ["peer": "you"])),
            L06IMListItem(id: "c:lin", kind: .conv, at: L06IMListClock.at(12, 10, 18, 31), title: L06People.name("lin"), preview: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), face: .person("lin"), person: "lin", route: L06IMListRoute(page: "im-chat", context: ["peer": "lin"])),
            L06IMListItem(id: "c:hubdm", kind: .conv, at: L06IMListClock.at(12, 7, 12, 0), title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), preview: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), face: .person("hub"), unread: 1, official: true, person: "hub", route: L06IMListRoute(page: "im-chat", context: ["peer": "hub"])),
            L06IMListItem(id: "c:bei", kind: .conv, at: L06IMListClock.at(12, 8, 9, 0), title: L06People.name("bei"), preview: CheinCopy(zh: "[语音]", en: "[Voice]"), face: .person("bei"), unread: 4, muted: true, person: "bei", route: L06IMListRoute(page: "im-chat", context: ["peer": "bei"]))
        ]
    }

    /// NOTES: kind 'act' = interaction (someone did something to you), 'sys' = notice.
    private static func notices() -> [L06IMListItem] {
        return [
            L06IMListItem(id: "n:n1", kind: .note, at: L06IMListClock.minutesAgo(2), title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "Ayou liked your post"), preview: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at Old Dock"), face: .person("you"), kindBadge: L06IMListKindBadge(symbol: "heart.fill", tint: CheinColor.strong), unread: 1, interaction: true, person: "you", route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            L06IMListItem(id: "n:n2", kind: .note, at: L06IMListClock.minutesAgo(18), title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), preview: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "\"I found the third clue too! In front of the coffee shop at Old Dock.\""), face: .person("lin"), kindBadge: L06IMListKindBadge(symbol: "bubble.left.fill", tint: CheinColor.strong), unread: 1, interaction: true, person: "lin", route: L06IMListRoute(page: "square", context: ["id": "p1"])),
            L06IMListItem(id: "n:n3", kind: .note, at: L06IMListClock.minutesAgo(62), title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), preview: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Meet at Old Dock 15 minutes early. Your e-ticket is in your ticket wallet."), face: .symbol("ticket", CheinColor.secondaryFill), unread: 1, system: true, route: L06IMListRoute(page: "ticket-detail", context: ["id": "k1"])),
            L06IMListItem(id: "n:n9", kind: .note, at: L06IMListClock.at(12, 11, 21, 3), title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), preview: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer remember to bring last time's clear card"), face: .person("host"), kindBadge: L06IMListKindBadge(symbol: "at", tint: CheinColor.strong), unread: 1, interaction: true, person: "host", route: L06IMListRoute(page: "channel-chat", context: ["channel": "c1"])),
            L06IMListItem(id: "n:n10", kind: .note, at: L06IMListClock.at(12, 10, 16, 20), title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund of ¥68 received"), preview: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · Refunded to WeChat Pay"), face: .symbol("bag", CheinColor.secondaryFill), system: true, route: L06IMListRoute(page: "order-list")),
            L06IMListItem(id: "n:n4", kind: .note, at: L06IMListClock.at(12, 10, 12, 40), title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), preview: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), face: .person("bei"), kindBadge: L06IMListKindBadge(symbol: "person.badge.plus", tint: CheinColor.strong), interaction: true, person: "bei", route: L06IMListRoute(page: "friend-profile", context: ["person": "bei"])),
            L06IMListItem(id: "n:n5", kind: .note, at: L06IMListClock.at(12, 10, 9, 15), title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), preview: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), face: .symbol("person.2", CheinColor.secondaryFill), system: true, route: L06IMListRoute(page: "club-detail", context: ["id": "c1"])),
            L06IMListItem(id: "n:n7", kind: .note, at: L06IMListClock.at(12, 8, 11, 0), title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application under review"), preview: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1–3 business days."), face: .symbol("storefront", CheinColor.secondaryFill), system: true, route: L06IMListRoute(page: "merchant-intro", state: "applied")),
            L06IMListItem(id: "n:n6", kind: .note, at: L06IMListClock.at(12, 7, 20, 0), title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol · City night walk opens for sign-up soon"), preview: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Sign-up opens Dec 15 at 10:00. Save it so you don't miss it."), face: .symbol("calendar", CheinColor.secondaryFill), system: true, route: L06IMListRoute(page: "activity-list"))
        ]
    }

    /// CH.invites.in / CH.invites.out (proto/pages/channel/im-list.js) at IV_AT.
    private static func invitations() -> [L06IMListItem] {
        return [
            L06IMListItem(id: "i:iv1", kind: .invite, at: L06IMListClock.at(12, 11, 14, 30), title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), preview: CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "invited you to collaborate · Bund Night Walk"), face: .symbol("person.2.fill", CheinColor.raised), unread: 1, invite: L06IMListInvite(topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), topicID: "t1", message: CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "I'd like you to be the NPC for stop 3 so we can get this route running together."), date: CheinCopy(zh: "12月20日", en: "Dec 20"), status: CheinCopy(zh: "待确认", en: "Pending"), tone: .wait)),
            L06IMListItem(id: "o:iv2", kind: .outvite, at: L06IMListClock.at(12, 6, 19, 20), title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), preview: CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · Suzhou Creek Film Project"), face: .symbol("person.2.fill", CheinColor.raised), invite: L06IMListInvite(topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), topicID: "t2", message: CheinCopy(zh: "一起办一场胶片夜拍吧。", en: "Let's hold a film-photo night shoot together."), date: CheinCopy(zh: "12月27日", en: "Dec 27"), status: CheinCopy(zh: "已接受", en: "Accepted"), tone: .ok)),
            L06IMListItem(id: "o:iv3", kind: .outvite, at: L06IMListClock.at(11, 30, 11, 0), title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), preview: CheinCopy(zh: "合作邀请 · 街头寻味猎人", en: "Collaboration invite · Street Food Hunter"), face: .symbol("person.2.fill", CheinColor.raised), invite: L06IMListInvite(topic: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), topicID: "t1", message: nil, date: CheinCopy(zh: "12月2日", en: "Dec 2"), status: CheinCopy(zh: "已拒绝", en: "Declined"), tone: .no))
        ]
    }

    /// SENT: things you sent besides collaboration invites, with delivery state.
    private static func sent() -> [L06IMListItem] {
        let plane = L06IMListKindBadge(symbol: "paperplane.fill", tint: CheinColor.secondaryFill)
        return [
            L06IMListItem(id: "s:s1", kind: .sent, at: L06IMListClock.at(12, 11, 20, 48), title: L06People.name("you"), preview: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), face: .person("you"), kindBadge: plane, person: "you", route: L06IMListRoute(page: "im-chat", context: ["peer": "you"]), delivery: .read),
            L06IMListItem(id: "s:s2", kind: .sent, at: L06IMListClock.at(12, 11, 15, 10), title: L06People.name("lin"), preview: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), face: .person("lin"), kindBadge: plane, person: "lin", delivery: .pending, sheet: L06IMListSentSheet(title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"), message: CheinCopy(zh: "林野还没有接受，邀请 48 小时内有效。", en: "Lin Ye hasn't accepted yet. The invite is valid for 48 hours."))),
            L06IMListItem(id: "s:s3", kind: .sent, at: L06IMListClock.at(12, 9, 22, 5), title: L06People.name("bei"), preview: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I've put together the Hangzhou route, sending it over"), face: .person("bei"), kindBadge: plane, person: "bei", route: L06IMListRoute(page: "im-chat", context: ["peer": "bei"]), delivery: .failed)
        ]
    }
}
