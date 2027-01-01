import Foundation
import SRCore

/// 剧情选择的几段话：每段有正文和几句可写的话，每句通向下一段。
public struct StoryEchoScript: Equatable, Sendable {
    public struct Option: Equatable, Sendable {
        public var text: String, to: String
        public init(_ text: String, to: String) { self.text = text; self.to = to }
    }
    public struct Scene: Equatable, Sendable {
        public var title: String, body: String, isEnd: Bool, options: [Option]
        public init(title: String = "", body: String = "", isEnd: Bool = false, options: [Option] = []) {
            self.title = title; self.body = body; self.isEnd = isEnd; self.options = options
        }
    }
    public var start: String, scenes: [String: Scene]
    public init(start: String, scenes: [String: Scene]) { self.start = start; self.scenes = scenes }

    static let maxDepth = 8

    /// 这份记录和当前剧情对得上吗：从开头走，每一句都得是那一段里真有的。
    public func fits(_ said: [StorySaid]) -> Bool {
        guard !said.isEmpty else { return false }
        var at = scenes[start]
        for one in said {
            guard let option = at?.options.first(where: { $0.text == one.text }) else { return false }
            at = scenes[option.to]
        }
        return true
    }

    /// 没有记录时，照结果倒推写过哪几句。只有一条走法对得上才算推出来；
    /// 推不出、或者有两条以上都说得通，就返回 nil，不替玩家编。
    public func guess(result: String) -> [StorySaid]? {
        let hits = paths(result: result)
        return hits.count == 1 ? hits[0] : nil
    }

    /// 该显示的那几句：这一局的 → 本机存的 → 倒推的。对不上的不用。
    public func resolve(memory: [StorySaid]? = nil, stored: [StorySaid]? = nil, result: String) -> [StorySaid]? {
        let lasts = Set(paths(result: result).compactMap { $0.last?.text })
        for record in [memory, stored] {
            if let record, fits(record), lasts.isEmpty || lasts.contains(record[record.count - 1].text) { return refreshed(record) }
        }
        return guess(result: result)
    }

    /// 正文以现在的剧情为准，字号、断行、停顿照当时。
    func refreshed(_ said: [StorySaid]) -> [StorySaid] {
        var at = scenes[start]
        return said.map { one in
            var one = one
            if let option = at?.options.first(where: { $0.text == one.text }) {
                at = scenes[option.to]
                one.after = at?.body ?? ""
            }
            return one
        }
    }

    /// 所有和结果对得上的走法。结局名有长有短时，只认最长的那个。
    func paths(result: String) -> [[StorySaid]] {
        guard !result.isEmpty else { return [] }
        var hits: [(key: Int, path: [StorySaid])] = []
        func walk(_ id: String, _ path: [StorySaid], _ depth: Int) {
            guard depth <= Self.maxDepth else { return }
            let scene = scenes[id]
            guard let scene, !scene.isEnd, !scene.options.isEmpty else {
                let title = Self.bare(scene?.title ?? ""), key = title.isEmpty ? path.last?.text ?? "" : title
                if !key.isEmpty, result.contains(key) { hits.append((key.count, path)) }
                return
            }
            for option in scene.options {
                walk(option.to, path + [StorySaid(text: option.text, after: scenes[option.to]?.body ?? "")], depth + 1)
            }
        }
        walk(start, [], 0)
        let best = hits.map(\.key).max()
        return hits.filter { $0.key == best && !$0.path.isEmpty }.map(\.path)
    }

    /// 「结局 · 她自己来拿」「结局一 · …」→「她自己来拿」
    static func bare(_ title: String) -> String {
        guard title.hasPrefix("结局") else { return title }
        var rest = title.dropFirst(2)
        if let mark = rest.first, "一二三四五六".contains(mark) { rest = rest.dropFirst() }
        rest = rest.drop(while: \.isWhitespace)
        guard rest.first == "·" else { return title }
        return String(rest.dropFirst().drop(while: \.isWhitespace))
    }
}

public extension StorySaid {
    /// 写完那一刻记下来。停顿 0...1 收成 0...9。
    static func written(_ text: String, after: String, fontSize: Double, lines: [String], dwell: [Double]) -> StorySaid {
        StorySaid(text: text, after: after, fontSize: fontSize, lines: lines,
                  dwell: dwell.map { $0.isFinite ? Int((min(1, max(0, $0)) * 9).rounded()) : 0 })
    }
}
