import Foundation
import SRCore

// 逐项判题：合同第 9 节 `POST check(stop, seq, payload)`，结果在 `run.judge`。
// 连线、分类、排序、选字走这里；选择、选图、剧情选择一次就判完，走现有接口。

public extension QZKind { var isStepwise: Bool { [.match, .sorting, .order, .spell].contains(self) } }

public extension QZPayload {
    /// `check` 的 payload。不逐项判的回 nil。
    func check(for body: QZBody) -> JSONValue? {
        func list(_ a: [String]) -> JSONValue { .array(a.map(JSONValue.string)) }
        switch (self, body) {
        case let (.pairs(list), .match):
            guard list.count == 1 else { return nil }
            return .object(["pair": .array([.string(list[0].left), .string(list[0].right)])])
        case let (.round(bin, rows, inside), .sorting): return .object(["cat": .string(bin), "rows": list(rows), "in": list(inside)])
        case let (.order(ids), .order): return .object(["order": list(ids)])
        case let (.slots(map), .spell(slots, _)): return .object(["text": .string(Self.text(map, slots))])
        default: return nil
        }
    }

    /// 匾上从左到右的字，本来就写好的字和隔断都算，一格一个。服务器也这么数。
    static func text(_ map: [Int: String], _ slots: [QZSlot]) -> String {
        slots.map { map[$0.index] ?? $0.char }.joined()
    }
}

/// 服务器的 `run.judge`。
public struct QZJudge: Codable, Equatable, Sendable {
    public var stop: Int, kind: QZKind, seq: Int, result: String, bad: [JSONValue], done: JSONValue
    /// 排序答错过以后的 `{text, at:{条目id: 第几条}}`。原样收着，写坏了也不影响别的字段。
    public var peek: JSONValue?
    public init(stop: Int, kind: QZKind, seq: Int, result: String, bad: [JSONValue] = [], done: JSONValue = .null, peek: JSONValue? = nil) {
        self.stop = stop; self.kind = kind; self.seq = seq; self.result = result; self.bad = bad; self.done = done; self.peek = peek
    }

    /// 换成画面认得的样子。选字回的是第几个字，换成格号。
    /// `word`：排序排对以后的大词，局里是 `run.words` 里这一站的 `text`。没判对时给了也不带出去。
    public func verdict(for body: QZBody, word: String? = nil) -> QZVerdict? {
        guard kind == body.kind else { return nil }
        let ids: [String]
        if case let .spell(slots, _) = body {
            ids = bad.compactMap { if let n = $0.whole, slots.indices.contains(n) { String(slots[n].index) } else { nil } }
        } else { ids = bad.compactMap(\.string) }
        switch result {
        case "step": return QZVerdict(.step, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body))
        case "solved": return QZVerdict(.right, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body), word: word)
        case "wrong": return QZVerdict(.wrong, wrongIDs: ids, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body), peek: shown(for: body))
        default: return nil
        }
    }

    /// 没有、字段不全、下标越界，都当没有。
    private func shown(for body: QZBody) -> QZPeek? {
        guard case let .order(items, _) = body, let peek, let text = peek["text"].text else { return nil }
        let ids = items.map(\.id)
        var at: [String: Int] = [:]
        for id in ids { at[id] = peek["at"][id].whole }
        let value = QZPeek(text: text, at: at)
        return value.fits(ids) ? value : nil
    }

    /// 分类做完了几轮。服务器只给 `placement`，一类一类按次序判：认下的条目里排得最后的那一类，就是做到了第几轮。
    private func rounds(for body: QZBody) -> Int? {
        guard case let .sorting(bins, _) = body, case let .placement(map)? = confirmed(for: body) else { return nil }
        return bins.lastIndex { map.values.contains($0.id) }.map { $0 + 1 }
    }

    /// 已经判对的；`solved` 以后就是要照现有接口交的整份。
    public func confirmed(for body: QZBody) -> QZPayload? {
        guard case let .object(o) = done else { return nil }
        switch body {
        case .match:
            guard case let .array(list)? = o["pairs"], !list.isEmpty else { return nil }
            return .pairs(list.compactMap { if case let .array(p) = $0, p.count == 2, let l = p[0].string, let r = p[1].string { QZPair(left: l, right: r) } else { nil } })
        case .sorting:
            guard case let .object(map)? = o["placement"], !map.isEmpty else { return nil }
            return .placement(map.compactMapValues(\.string))
        case .order:
            guard case let .array(list)? = o["order"], !list.isEmpty else { return nil }
            return .order(list.compactMap(\.string))
        case let .spell(slots, _):
            guard let text = o["text"]?.string, !text.isEmpty else { return nil }
            let chars = text.map(String.init)
            guard slots.count == chars.count else { return nil }
            return .slots(Dictionary(uniqueKeysWithValues: zip(slots, chars).filter { $0.0.isFillable }.map { ($0.0.index, $0.1) }))
        default: return nil
        }
    }
}

private extension JSONValue { var string: String? { if case let .string(s) = self { s } else { nil } } }
