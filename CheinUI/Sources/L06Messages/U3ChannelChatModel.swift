import SwiftUI
import CheinDesign
import CheinRoute

/// u3 · 12-22 channel-chat / im-chat. One switch per v1 feature that has no backend endpoint yet.
/// They are on where samples are allowed (previews, CheinHost) and off in every signed-in build until the endpoint lands (handoff/u3 README rule 6).
enum U3ChannelChatCapability {
    /// 编辑 — needs `api/im/edit`.
    static var edit: Bool { CheinData.samplesAllowed }
    /// 撤回 — needs `api/im/recall`.
    static var recall: Bool { CheinData.samplesAllowed }
    /// 置顶 — needs `api/im/pin` / `unpin` and the pinned message in the conversation payload.
    static var pin: Bool { CheinData.samplesAllowed }
    /// 慢速模式 — needs the slow-mode interval in the conversation payload and the "too fast" send error.
    static var slowMode: Bool { CheinData.samplesAllowed }
    /// 查找聊天记录 — needs `api/im/search` (draft server PR im-dm-gate-group-extras).
    static var search: Bool { CheinData.samplesAllowed }
    /// 私信请求 — needs the request state in the conversation payload (draft server PR im-dm-gate-group-extras).
    static var requests: Bool { CheinData.samplesAllowed }
    /// 进入本场 in a team's chat — needs `playTogether` on and the team's current game.
    static var teamRun: Bool { CheinData.samplesAllowed }
}

/// A group poll. `L06Bubble` has no poll kind yet, so polls sit beside the shared chat model and are anchored after
/// a message id (`after == nil` = at the end). Live polls map to `api/im/poll/{create,vote,close,result}`.
struct U3ChannelChatPoll: Identifiable, Equatable {
    struct Option: Identifiable, Equatable {
        let id: Int
        let title: CheinCopy
        var votes: Int
    }

    /// Server limits (handoff/u3b/chats.md §2).
    static let minOptions = 2
    static let maxOptions = 10
    static let questionLimit = 200
    static let optionLimit = 100

    let id: String
    let author: String
    let question: CheinCopy
    var options: [Option]
    var mine: Int?
    var after: String?
    /// Server field `deadlineAt`; nil = 不限.
    var deadline: Date? = nil
    /// Ended by the creator (`api/im/poll/close`).
    var closed = false

    var total: Int { options.reduce(0) { $0 + $1.votes } }

    /// Closed by the creator, or past its deadline.
    func isClosed(at now: Date = .now) -> Bool {
        closed || (deadline.map { $0 <= now } ?? false)
    }

    /// The option(s) with the most votes; a closed poll paints them white.
    var leaders: Set<Int> {
        let top = options.map(\.votes).max() ?? 0
        guard top > 0 else { return [] }
        return Set(options.indices.filter { options[$0].votes == top })
    }

    func share(_ index: Int) -> CGFloat {
        guard total > 0, options.indices.contains(index) else { return 0 }
        return CGFloat(options[index].votes) / CGFloat(total)
    }

    /// One tap votes; a tap on another option moves the vote.
    mutating func vote(_ index: Int) {
        guard !isClosed(), options.indices.contains(index), mine != index else { return }
        if let old = mine, options.indices.contains(old) { options[old].votes -= 1 }
        options[index].votes += 1
        mine = index
    }

    /// Sample poll from the approved drawing (林野 · 结束以后去哪？). Previews and CheinHost only.
    static func samples(room: String, voted: Bool) -> [U3ChannelChatPoll] {
        #if DEBUG
        guard room == "c1" else { return [] }
        var poll = U3ChannelChatPoll(
            id: "u3-poll-1",
            author: "lin",
            question: CheinCopy(zh: "结束以后去哪？", en: "Where to after?"),
            options: [
                Option(id: 0, title: CheinCopy(zh: "生煎", en: "Pan-fried buns"), votes: 7),
                Option(id: 1, title: CheinCopy(zh: "便利店坐着", en: "Sit at the corner shop"), votes: 3),
                Option(id: 2, title: CheinCopy(zh: "直接回家", en: "Straight home"), votes: 2)
            ],
            mine: nil,
            after: nil
        )
        if voted { poll.vote(0) }
        return [poll]
        #else
        return []
        #endif
    }

    /// handoff/u3b/poll.html phone 2: 8 · 3 · 2, closed by 林野.
    static func closedSample() -> U3ChannelChatPoll? {
        #if DEBUG
        guard var poll = samples(room: "c1", voted: false).first else { return nil }
        for (index, votes) in [8, 3, 2].enumerated() where poll.options.indices.contains(index) { poll.options[index].votes = votes }
        poll.closed = true
        return poll
        #else
        return nil
        #endif
    }
}

/// 什么时候截止 in the poll form: 不限 / 1 小时后 / 今晚 22:00 / 自己选 (system date picker, must be in the future).
enum U3ChannelChatPollDeadline: Hashable {
    case none, hour, tonight, custom

    static let all: [U3ChannelChatPollDeadline] = [.none, .hour, .tonight, .custom]

    /// 今晚 22:00 turns into 明晚 22:00 once it has passed.
    static func tonight(after now: Date = .now) -> Date {
        let calendar = Calendar.current
        let today = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: now) ?? now
        return today > now ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    func title(now: Date = .now) -> CheinCopy {
        switch self {
        case .none: CheinCopy(zh: "不限", en: "No limit")
        case .hour: CheinCopy(zh: "1 小时后", en: "In 1 hour")
        case .tonight:
            Calendar.current.isDate(Self.tonight(after: now), inSameDayAs: now)
                ? CheinCopy(zh: "今晚 22:00", en: "Tonight 22:00")
                : CheinCopy(zh: "明晚 22:00", en: "Tomorrow 22:00")
        case .custom: CheinCopy(zh: "自己选", en: "Pick")
        }
    }

    /// The `deadlineAt` to send, or nil for 不限. `custom` uses the picked date.
    func date(custom: Date, now: Date = .now) -> Date? {
        switch self {
        case .none: nil
        case .hour: now.addingTimeInterval(3600)
        case .tonight: Self.tonight(after: now)
        case .custom: custom
        }
    }
}

/// Picture message states (handoff/u3b/chat-photos.html phone 3). `nil` = shown normally.
enum U3ChannelChatPhotoState: Equatable {
    /// Ring over the picture while it uploads.
    case sending
    /// 审核中，只有你能看到 — blurred, sender only. Others see nothing yet.
    case review
    /// 这张没有通过审核 — sender only. Others never saw it.
    case rejected
    /// 图片已移除 — what the others see after it was taken down.
    case removed

    /// Under review or rejected pictures from someone else are not listed at all.
    func hidden(mine: Bool) -> Bool { !mine && (self == .review || self == .rejected) }
}

/// event / club cards (handoff/u3b/send-to-chat.html phone 2). Price and places left are loaded on the page, never
/// printed on the card. A type this build does not know shows 请更新后查看.
struct U3ChannelChatShareCard: Equatable {
    enum Kind: String, Equatable { case event, club, unknown }

    let id: String
    let author: String
    let kind: Kind
    let title: CheinCopy
    let line: CheinCopy
    let picture: String?
    /// Page id and context to open.
    let page: String?
    let context: [String: String]
    var after: String?

    /// Maps the wire `card.type`; anything unknown becomes `.unknown`.
    static func kind(wire: String) -> Kind { Kind(rawValue: wire) ?? .unknown }

    static func samples(author: String, after: String?) -> [U3ChannelChatShareCard] {
        #if DEBUG
        return [
            U3ChannelChatShareCard(id: "u3-card-event", author: author, kind: .event, title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), line: CheinCopy(zh: "12月26日 周六 19:30 · 老码头", en: "Sat Dec 26 19:30 · Old Dock"), picture: "club_apply_hero.jpg", page: "activity-detail", context: ["id": "a1"], after: after),
            U3ChannelChatShareCard(id: "u3-card-club", author: author, kind: .club, title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), line: CheinCopy(zh: "上海 · 86 人", en: "Shanghai · 86 people"), picture: "fe-night.jpg", page: "club-detail", context: ["id": "c1"], after: after),
            U3ChannelChatShareCard(id: "u3-card-new", author: author, kind: .unknown, title: CheinCopy(zh: "", en: ""), line: CheinCopy(zh: "", en: ""), picture: nil, page: nil, context: [:], after: after)
        ]
        #else
        return []
        #endif
    }
}

/// What the message list draws: a message from the shared `L06ChatBox`, a poll, or a message waiting for the network.
/// Both chats (群聊 and one-person) draw this one list: the shared model's messages plus polls, cards and the offline queue.
enum U3ChannelChatItem: Identifiable, Equatable {
    case bubble(L06Bubble)
    case poll(U3ChannelChatPoll)
    case card(U3ChannelChatShareCard)
    case queued(id: String, text: CheinCopy)

    var id: String {
        switch self {
        case .bubble(let bubble): bubble.id
        case .poll(let poll): poll.id
        case .card(let card): card.id
        case .queued(let id, _): id
        }
    }

    var author: String {
        switch self {
        case .bubble(let bubble): bubble.author
        case .poll(let poll): poll.author
        case .card(let card): card.author
        case .queued: "me"
        }
    }

    /// Centred lines break a run of one person's messages.
    var isLine: Bool {
        if case .bubble(let bubble) = self { return [.system, .recalled].contains(bubble.kind) }
        return false
    }

    var startsDay: Bool {
        if case .bubble(let bubble) = self { return bubble.time != nil }
        return false
    }

    /// Merge the shared model's messages with polls and cards (anchored after a message) and the offline queue.
    /// Pictures someone else sent that are still under review or rejected are left out.
    static func merge(_ messages: [L06Bubble], polls: [U3ChannelChatPoll], cards: [U3ChannelChatShareCard] = [], photos: [String: U3ChannelChatPhotoState] = [:], queued: [(String, CheinCopy)]) -> [U3ChannelChatItem] {
        var out: [U3ChannelChatItem] = []
        let ids = Set(messages.map(\.id))
        for bubble in messages {
            if !(photos[bubble.id]?.hidden(mine: bubble.author == "me") ?? false) { out.append(.bubble(bubble)) }
            for poll in polls where poll.after == bubble.id { out.append(.poll(poll)) }
            for card in cards where card.after == bubble.id { out.append(.card(card)) }
        }
        for poll in polls where poll.after == nil || !ids.contains(poll.after ?? "") { out.append(.poll(poll)) }
        for card in cards where card.after == nil || !ids.contains(card.after ?? "") { out.append(.card(card)) }
        out += queued.map { .queued(id: $0.0, text: $0.1) }
        return out
    }

    /// The clock shown above a message in the one-person chat: the hh:mm of its own time label, otherwise carried over
    /// from the message before it; local messages use the time they were written (`stamps`).
    static func clocks(_ list: [U3ChannelChatItem], stamps: [String: String]) -> [String: String] {
        var out: [String: String] = [:]
        var carried = ""
        for item in list {
            if let stamp = stamps[item.id] {
                carried = stamp
            } else if case .bubble(let bubble) = item, let label = bubble.time?.zh, let range = label.range(of: #"\d{1,2}:\d{2}$"#, options: .regularExpression) {
                carried = String(label[range])
            }
            out[item.id] = carried
        }
        return out
    }

    /// A day line in the one-person chat only when the label names another day (昨天, 12月1日).
    var dayLine: CheinCopy? {
        guard case .bubble(let bubble) = self, let time = bubble.time else { return nil }
        let strip: (String) -> String = { $0.replacingOccurrences(of: #"\s*\d{1,2}:\d{2}$"#, with: "", options: .regularExpression) }
        let zh = strip(time.zh)
        guard !zh.isEmpty, zh != "今天", zh != "刚刚" else { return nil }
        return CheinCopy(zh: zh, en: strip(time.en))
    }
}

/// Sheets on this page, one at a time (NATIVE-RULES §3.3): the next one opens after the current one is dismissed.
enum U3ChannelChatSheet: String, Identifiable {
    case send, photos, places, routes, poll, mention, search
    var id: String { rawValue }
}

/// One row of 查找聊天记录 (needs `api/im/search` for history beyond what is loaded).
struct U3ChannelChatSearchRow: Identifiable {
    let id: String
    let who: String
    let text: String
}

enum U3ChannelChatNames {
    /// The drawing has no role tags: "群主·老陈" shows as "老陈".
    static func display(_ id: String) -> CheinCopy {
        // A live chat's names come from the server, never from the sample people.
        if let name = U3ChatLiveNames.name(id) { return CheinCopy(zh: name, en: name) }
        if id.hasPrefix("u"), Int(id.dropFirst()) != nil { return CheinCopy(zh: "用户", en: "Member") }
        let base = L06People.name(id)
        let zh = base.zh.components(separatedBy: "·").last ?? base.zh
        return CheinCopy(zh: zh, en: base.en)
    }
}
