import Foundation
import SRCore

// 支线那道题：题面在 `run.side.question`，交给 `POST side`，站号算 0。

public extension QZQuestion {
    /// 剧情选择的题面服务器一次给一步。别的题型和现有玩法的下发格式一样，由主机照现有玩法那样换，这里回 nil。
    init?(side: SideQuestion, id: String) {
        guard side.kind == .story, let step = QZStoryStep(side: side) else { return nil }
        self.init(id: id, title: "", body: .story(step))
    }
}

public extension QZStoryStep {
    init?(side: SideQuestion) {
        guard case let .object(o) = side.config, case let .array(steps)? = o["steps"], case let .object(s)? = steps.first, case let .string(id)? = s["id"] else { return nil }
        func text(_ v: JSONValue?) -> String { if case let .string(t)? = v { t } else { "" } }
        var options: [QZItem] = []
        if case let .array(list)? = s["options"] {
            options = list.compactMap { if case let .object(one) = $0, case let .string(id)? = one["id"] { QZItem(id: id, text: text(one["label"])) } else { nil } }
        }
        self.init(id: id, text: text(s["body"]), options: options, terminal: s["terminal"] == .bool(true))
    }
}

public extension QZPayload {
    /// `side` 的 payload。剧情选择只交 `{"optionId"}`，其余和现有玩法一样。
    var side: JSONValue {
        func strings(_ a: [String]) -> JSONValue { .array(a.map(JSONValue.string)) }
        return switch self {
        case let .branch(_, id): .object(["optionId": .string(id)])
        case let .pick(index, id): .object(["mode": .string("pick"), "index": .number(Double(index)), "optionId": .string(id)])
        case let .picks(ids): .object(["mode": .string("pick"), "optionIds": strings(ids)])
        case let .slots(map): .object(["slots": .object(Dictionary(uniqueKeysWithValues: map.map { (String($0.key), .string($0.value)) }))])
        case let .order(ids): .object(["order": strings(ids)])
        case let .pairs(list): .object(["pairs": .array(list.map { strings([$0.left, $0.right]) })])
        case let .placement(map): .object(["placement": .object(map.mapValues(JSONValue.string))])
        case let .round(bin, rows, inside): .object(["cat": .string(bin), "rows": strings(rows), "in": strings(inside)])
        }
    }
}

public extension QZVerdict {
    /// 交完支线以后，照服务器现在的样子说这一次算什么。剧情选择没有对错，没走完就是下一步。
    init(side: RunState.Side, kind: QZKind) {
        let reply = side.reply ?? ""
        if side.done { self.init(kind == .story ? .ended : .right, reply: reply) }
        else if kind == .story, let next = side.question.flatMap(QZStoryStep.init(side:)) { self.init(.next(next), reply: reply) }
        else { self.init(.wrong, reply: reply) }
    }
}

public extension RunState {
    /// 掷骰的局：这一站判到哪了 → 画面认得的样子，排对以后的大词（`words`）一起带上。支线是 0。
    func verdict(stop: Int, for body: QZBody, tried: [String]? = nil) -> QZVerdict? {
        judges["\(stop)"].flatMap { QZJudge($0).verdict(for: body, word: words.first { $0.stop == stop }?.text, tried: tried) }
    }
}

public extension QZJudge {
    init(_ j: RunJudge) {
        self.init(stop: j.stop, kind: QZKind(rawValue: j.kind.rawValue)!, seq: j.seq, result: j.result.rawValue, bad: j.bad, done: j.done, peek: j.peek, text: j.text)
    }
}
