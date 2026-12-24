import Foundation
import SRCore

/// 跟在一句话最后一个字后面的东西。不单独占一行。
public struct StoryPageTail: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case rolled(DieResult), entry(label: String) }
    public let id: String
    public var kind: Kind
}

/// 页面从上到下的一行：一个块，加上跟在它句尾的骰子。
public struct StoryPageRow: Identifiable, Equatable, Sendable {
    public let id: String
    public var kind: StoryBlock.Kind
    public var tails: [StoryPageTail]
}

public enum StoryHold: Equatable, Sendable {
    case stop(StoryStop), die
    public var id: Int { if case .stop(let stop) = self { stop.id } else { -1 } }
}

public enum StoryPageFlow {
    /// 按 `blocks` 的顺序排，一块不丢。骰子并到前一句正文的句尾；前面不是正文时自成一行。
    /// `heard`：这一次进来，题的收尾刚说过的那句，键是第几站。故事里同一站后面一字不差的那一段就不再出，骰子仍在原来的地方。
    public static func rows(_ blocks: [StoryBlock], heard: [Int: String] = [:]) -> [StoryPageRow] {
        var out: [StoryPageRow] = []
        let told = heard.isEmpty ? [] : repeats(blocks, heard: heard)
        for block in blocks where !told.contains(block.id) {
            let tail: StoryPageTail
            switch block.kind {
            case .roll(let roll): tail = StoryPageTail(id: block.id, kind: .rolled(roll))
            case .rollEntry(let label): tail = StoryPageTail(id: block.id, kind: .entry(label: label))
            case .text(let text):
                // 一个换行就是一段，段和段之间空得一样；最后一段用块自己的 id，骰子跟着它。
                let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                for (i, line) in lines.enumerated() {
                    out.append(StoryPageRow(id: i == lines.count - 1 ? block.id : "\(block.id)/\(i)", kind: .text(line), tails: []))
                }
                continue
            default:
                out.append(StoryPageRow(id: block.id, kind: block.kind, tails: []))
                continue
            }
            if let last = out.last, case .text = last.kind { out[out.count - 1].tails.append(tail) }
            else { out.append(StoryPageRow(id: block.id, kind: .text(""), tails: [tail])) }
        }
        return out
    }

    /// 题里刚说过、故事又要说一遍的那几块。只看那一站到下一站之间，一站最多一块。
    static func repeats(_ blocks: [StoryBlock], heard: [Int: String]) -> Set<String> {
        func plain(_ text: String) -> String {
            text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
        }
        var out: Set<String> = [], waiting: String?
        for block in blocks {
            switch block.kind {
            case .stop(let stop):
                waiting = nil
                if case .done = stop.state, let line = heard[stop.id].map(plain), !line.isEmpty { waiting = line }
            case .text(let text):
                if let line = waiting, plain(text) == line { out.insert(block.id); waiting = nil }
            default: break
            }
        }
        return out
    }

    /// 块 id → 它所在的那一行的 id。骰子的 id 指向它跟着的那句。
    public static func rowID(of blockID: String, in rows: [StoryPageRow]) -> String? {
        rows.first { $0.id == blockID || $0.tails.contains { $0.id == blockID } }?.id
    }

    /// 挡着下一章的那一站。支线不算，它不挡主线。
    public static func pendingStop(_ blocks: [StoryBlock], in run: StoryRunSnapshot) -> StoryStop? {
        for case .stop(let stop) in blocks.map(\.kind) where run.holds(stop) { return stop }
        return nil
    }

    /// 挡在前面的：一站，或者路上那颗还没掷的骰子。骰子只挡结尾，不挡下一章。
    public static func hold(_ blocks: [StoryBlock], in run: StoryRunSnapshot, last: Bool) -> StoryHold? {
        if run.phase == .start || run.phase == .points { return .die }
        if let stop = pendingStop(blocks, in: run) { return .stop(stop) }
        return last && run.rollable == .mid ? .die : nil
    }

    /// 做完的站。
    public static func doneStops(_ blocks: [StoryBlock]) -> Set<Int> {
        var out: Set<Int> = []
        for case .stop(let stop) in blocks.map(\.kind) { if case .done = stop.state { out.insert(stop.id) } }
        return out
    }

    /// 掷完之后新长出来的几行：先等 0.25 秒，之后每行隔 0.26 秒。
    public static func growth(old: Set<String>, new: [String]) -> [String: Double] {
        var out: [String: Double] = [:]
        for id in new where !old.contains(id) { out[id] = 0.25 + Double(out.count) * 0.26 }
        return out
    }
}
