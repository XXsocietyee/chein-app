import Foundation

/// 跟在一句话最后一个字后面的东西。不单独占一行。
public struct StoryPageTail: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case rolled(StoryRoll), entry(label: String) }
    public let id: String
    public var kind: Kind
}

/// 页面从上到下的一行：一个块，加上跟在它句尾的骰子。
public struct StoryPageRow: Identifiable, Equatable, Sendable {
    public let id: String
    public var kind: StoryBlock.Kind
    public var tails: [StoryPageTail]
}

public enum StoryPageFlow {
    /// 按 `blocks` 的顺序排，一块不丢。骰子并到前一句正文的句尾；前面不是正文时自成一行。
    public static func rows(_ blocks: [StoryBlock]) -> [StoryPageRow] {
        var out: [StoryPageRow] = []
        for block in blocks {
            let tail: StoryPageTail
            switch block.kind {
            case .roll(let roll): tail = StoryPageTail(id: block.id, kind: .rolled(roll))
            case .rollEntry(let label): tail = StoryPageTail(id: block.id, kind: .entry(label: label))
            default:
                out.append(StoryPageRow(id: block.id, kind: block.kind, tails: []))
                continue
            }
            if let last = out.last, case .text = last.kind { out[out.count - 1].tails.append(tail) }
            else { out.append(StoryPageRow(id: block.id, kind: .text(""), tails: [tail])) }
        }
        return out
    }

    /// 块 id → 它所在的那一行的 id。骰子的 id 指向它跟着的那句。
    public static func rowID(of blockID: String, in rows: [StoryPageRow]) -> String? {
        rows.first { $0.id == blockID || $0.tails.contains { $0.id == blockID } }?.id
    }

    /// 句尾还没掷的骰子顶替句号，所以那一句最后的「。」不写；其他正文一字不改。
    public static func sentence(_ text: String, tails: [StoryPageTail]) -> String {
        guard tails.contains(where: { if case .entry = $0.kind { true } else { false } }) else { return text }
        var cut = text[...]
        while let c = cut.last, c.isWhitespace { cut.removeLast() }
        guard cut.last == "。" else { return text }
        return String(cut.dropLast())
    }

    /// 这一章里还没做完的第一站。支线不算，它不挡主线。
    public static func pendingStop(_ blocks: [StoryBlock]) -> StoryStop? {
        for case .stop(let stop) in blocks.map(\.kind) {
            if case .done = stop.state { continue }
            return stop
        }
        return nil
    }

    /// 掷完或做完之后新长出来的几行：先等 0.25 秒，之后每行隔 0.26 秒。
    public static func growth(old: Set<String>, new: [String]) -> [String: Double] {
        var out: [String: Double] = [:]
        for id in new where !old.contains(id) { out[id] = 0.25 + Double(out.count) * 0.26 }
        return out
    }
}
