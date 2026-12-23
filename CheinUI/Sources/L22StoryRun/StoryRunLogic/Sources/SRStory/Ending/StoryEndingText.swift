import Foundation
import SRCore

/// 结局的最后几行：一句一行。照原型 echo.js 的 `split` 和 `epilogue`。
public enum StoryEndingText {
    private static let open: Set<Character> = Set("「“『（"), close: Set<Character> = Set("」”』）")
    private static let stop: Set<Character> = Set("。！？!?…"), stopBefore: Set<Character> = Set("。！？…")
    private static let ender: Set<Character> = Set("。！？!?…」”』"), glue: Set<Character> = Set("。！？!?…」”』）")

    /// 拆成一句一句。引号里不拆，省略号、连着的叹号不拆开。
    public static func split(_ text: String) -> [String] {
        let all = Array(text)
        var out: [String] = [], depth = 0, now = ""
        func push() {
            let line = now.trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { out.append(line) }
            now = ""
        }
        for (i, c) in all.enumerated() {
            now.append(c)
            if open.contains(c) { depth += 1 }
            if close.contains(c) { depth = max(0, depth - 1) }
            guard depth == 0, ender.contains(c) else { continue }
            let ended = stop.contains(c) || (i > 0 && stopBefore.contains(all[i - 1]))
            let runsOn = i + 1 < all.count && glue.contains(all[i + 1])
            if ended && !runsOn { push() }
        }
        push()
        return out
    }

    public static func paragraphs(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    public struct Tail: Equatable, Sendable {
        public var head: String     // 太长时留在正文里的前半段
        public var rows: [String]   // 单独一行一行的
        public var isLong: Bool
    }

    /// 最后一段分成收尾的几行：最多四行，合起来不超过 96 个字，再多的留在正文里。
    public static func tail(_ paragraph: String) -> Tail {
        var rows = split(paragraph), head = ""
        while rows.count > 1, rows.count > 4 || rows.joined().count > 96 { head += rows.removeFirst() }
        return Tail(head: head, rows: rows, isLong: rows.joined().count > 60)
    }
}

/// 收尾几行的版式。圆满：居中，收拢。遗憾：靠左，越散越远。
public struct StoryEndingShape: Equatable, Sendable {
    public var centered: Bool, isLong: Bool, count: Int
    /// 哪一版只看服务器给的 `perfect`；没有掷骰配置的按圆满排。
    public init(perfect: Bool?, tail: StoryEndingText.Tail) {
        centered = perfect != false; isLong = tail.isLong; count = tail.rows.count
    }
    /// 第 i 行的字号（以正文 17 为准的设计值，界面再跟系统字号放大）。
    public func size(_ i: Int) -> Double {
        guard i == count - 1 else { return isLong ? 18.5 : 21 }
        return centered ? (isLong ? 23 : 27) : (isLong ? 19 : 21)
    }
    /// 第 i 行和下一行隔多远。
    public func gap(after i: Int) -> Double {
        guard i < count - 1 else { return 0 }
        let last = i == count - 2
        return centered ? 34 + (last ? 52 : 0) : 30 + Double(i) * 30 + (last ? 40 : 0)
    }
}
