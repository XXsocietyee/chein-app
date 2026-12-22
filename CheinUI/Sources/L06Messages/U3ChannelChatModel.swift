import SwiftUI
import CheinDesign

/// u3 · 12-22 channel-chat / im-chat. One switch per v1 feature that has no backend endpoint yet.
/// They are on in DEBUG (previews, CheinHost) and off in release until the endpoint lands (handoff/u3 README rule 6).
enum U3ChannelChatCapability {
    #if DEBUG
    /// 编辑 — needs `api/im/edit`.
    static let edit = true
    /// 撤回 — needs `api/im/recall`.
    static let recall = true
    /// 置顶 — needs `api/im/pin` / `unpin` and the pinned message in the conversation payload.
    static let pin = true
    /// 慢速模式 — needs the slow-mode interval in the conversation payload and the "too fast" send error.
    static let slowMode = true
    #else
    static let edit = false
    static let recall = false
    static let pin = false
    static let slowMode = false
    #endif
}

/// A group poll. `L06Bubble` has no poll kind yet, so polls sit beside the shared chat model and are anchored after
/// a message id (`after == nil` = at the end). Live polls map to `api/im/poll/{create,vote,close,result}`.
struct U3ChannelChatPoll: Identifiable, Equatable {
    struct Option: Identifiable, Equatable {
        let id: Int
        let title: CheinCopy
        var votes: Int
    }

    let id: String
    let author: String
    let question: CheinCopy
    var options: [Option]
    var mine: Int?
    var after: String?

    var total: Int { options.reduce(0) { $0 + $1.votes } }

    func share(_ index: Int) -> CGFloat {
        guard total > 0, options.indices.contains(index) else { return 0 }
        return CGFloat(options[index].votes) / CGFloat(total)
    }

    /// One tap votes; a tap on another option moves the vote.
    mutating func vote(_ index: Int) {
        guard options.indices.contains(index), mine != index else { return }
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
}

/// What the message list draws: a message from the shared `L06ChatBox`, a poll, or a message waiting for the network.
enum U3ChannelChatItem: Identifiable, Equatable {
    case bubble(L06Bubble)
    case poll(U3ChannelChatPoll)
    case queued(id: String, text: CheinCopy)

    var id: String {
        switch self {
        case .bubble(let bubble): bubble.id
        case .poll(let poll): poll.id
        case .queued(let id, _): id
        }
    }

    var author: String {
        switch self {
        case .bubble(let bubble): bubble.author
        case .poll(let poll): poll.author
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

    /// Merge the shared model's messages with polls (anchored after a message) and the offline queue.
    static func merge(_ messages: [L06Bubble], polls: [U3ChannelChatPoll], queued: [(String, CheinCopy)]) -> [U3ChannelChatItem] {
        var out: [U3ChannelChatItem] = []
        let ids = Set(messages.map(\.id))
        for bubble in messages {
            out.append(.bubble(bubble))
            for poll in polls where poll.after == bubble.id { out.append(.poll(poll)) }
        }
        for poll in polls where poll.after == nil || !ids.contains(poll.after ?? "") { out.append(.poll(poll)) }
        out += queued.map { .queued(id: $0.0, text: $0.1) }
        return out
    }
}

/// Sheets on this page, one at a time (NATIVE-RULES §3.3): the next one opens after the current one is dismissed.
enum U3ChannelChatSheet: String, Identifiable {
    case send, photos, places, routes, poll, mention
    var id: String { rawValue }
}

enum U3ChannelChatNames {
    /// The drawing has no role tags: "群主·老陈" shows as "老陈".
    static func display(_ id: String) -> CheinCopy {
        let base = L06People.name(id)
        let zh = base.zh.components(separatedBy: "·").last ?? base.zh
        return CheinCopy(zh: zh, en: base.en)
    }
}
