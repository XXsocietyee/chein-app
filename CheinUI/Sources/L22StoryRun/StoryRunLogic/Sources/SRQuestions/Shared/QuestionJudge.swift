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

/// 服务器的 `run.judge`（掷骰的局），或者 `judges[nodeId]`（别的局，没有站号）。
public struct QZJudge: Codable, Equatable, Sendable {
    /// 没有掷骰的局不带站号。
    public var stop: Int?
    public var kind: QZKind, seq: Int, result: String, bad: [JSONValue], done: JSONValue
    /// 排序答错过以后的 `{text, at:{条目id: 第几条}}`。原样收着，写坏了也不影响别的字段。
    public var peek: JSONValue?
    /// 这道题还能错几次；nil 是不限次数，或者掷骰的局。
    public var left: Int?
    /// 判错时作者写的那一句，没写就没有。
    public var text: String?
    public init(stop: Int? = nil, kind: QZKind, seq: Int, result: String, bad: [JSONValue] = [], done: JSONValue = .null, peek: JSONValue? = nil,
                left: Int? = nil, text: String? = nil) {
        self.stop = stop; self.kind = kind; self.seq = seq; self.result = result; self.bad = bad; self.done = done; self.peek = peek
        self.left = left; self.text = text
    }

    /// 换成画面认得的样子。选字回的是第几个字，换成格号。
    /// `word`：排序排对以后的大词，局里是 `run.words` 里这一站的 `text`。没判对时给了也不带出去。
    /// `tried`：刚交的那一份排序。`peek.at` 只写每一截头一条在第几，后面几条要照它往下数；重进以后没有这一份，数不出来就不露字。
    public func verdict(for body: QZBody, word: String? = nil, tried: [String]? = nil) -> QZVerdict? {
        guard kind == body.kind else { return nil }
        let ids: [String]
        if case let .spell(slots, _) = body {
            ids = bad.compactMap { if let n = $0.whole, slots.indices.contains(n) { String(slots[n].index) } else { nil } }
        } else { ids = bad.compactMap(\.string) }
        switch result {
        case "step": return QZVerdict(.step, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body))
        case "solved": return QZVerdict(.right, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body), word: word)
        case "wrong":
            return QZVerdict(.wrong, reply: QZKit.said(text), wrongIDs: ids, seq: seq, confirmed: confirmed(for: body), rounds: rounds(for: body), peek: shown(for: body, tried))
        default: return nil
        }
    }

    /// 错过几次（小程序 machine.js 的 `slips()`）：一路没错的话该判几次，多出来的就是错过的。「重新来过」以后也还算。
    /// 分类中间空着的那一类，老服务器不给 `rounds`，从 `placement` 里看不出来，那时宁可算错过。
    public func slips(for body: QZBody) -> Int {
        guard kind == body.kind else { return 0 }
        let clean: Int
        switch body {
        case .match: clean = done["pairs"].list.count
        // 最后两类一次分完，所以全做完是类数减一次
        case let .sorting(bins, _): clean = result == "solved" ? bins.count - 1 : rounds(for: body) ?? 0
        default: clean = result == "solved" ? 1 : 0
        }
        return max(0, seq - clean)
    }

    /// 没有、数不全、下标越界、两条挤在一处，都当没有。
    private func shown(for body: QZBody, _ tried: [String]?) -> QZPeek? {
        guard case let .order(items, _) = body, let peek, let text = peek["text"].text else { return nil }
        let ids = items.map(\.id)
        var at: [String: Int] = [:]
        for id in ids { at[id] = peek["at"][id].whole }
        if let tried, tried.count == ids.count, Set(tried) == Set(ids) {
            var place: Int?
            for id in tried { place = at[id] ?? place.map { $0 + 1 }; at[id] = place }
        }
        let value = QZPeek(text: text, at: at)
        return value.fits(ids) && Set(at.values).count == ids.count ? value : nil
    }

    /// 分类做完了几类，空的也算。服务器给了 `done.rounds` 就用它。
    /// 老服务器只给 `placement`，一类一类按次序判：认下的条目里排得最后的那一类，就是做到了第几轮。
    private func rounds(for body: QZBody) -> Int? {
        guard case let .sorting(bins, _) = body else { return nil }
        if let n = done["rounds"].whole { return max(0, min(bins.count, n)) }
        if case let .object(cats) = done["cats"] {
            let count = bins.prefix { cats[$0.id] != nil }.count
            if count > 0 { return count }
        }
        guard case let .placement(map)? = confirmed(for: body) else { return nil }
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
