import Foundation
import SRCore
@testable import SRQuestions

/// 网络那边的假实现，照合同第 9 节和 `rules.js` 的 `plainCheck`：一道题错几步只算一次，次数用完就结束，同一个 seq 回同一份。
/// 答案只在这里，是测试用的；产品里没有。
actor StepFakeWire: QZStepWire {
    enum Fault: Equatable, Sendable {
        /// 没送到服务器。
        case dropped
        /// 服务器判了，回应丢在路上。
        case lost
        case code(String)
        /// 老后端没有这个接口。
        case missing
    }
    enum Answer: Sendable {
        case match([String: String]), sorting([String: String]), order([String]), spell(String)
    }

    let answer: Answer, limit: Int?, word: String?
    private(set) var log: [String] = []
    private(set) var tries = 0
    private(set) var ids: [String] = []
    private var faults: [Fault?] = []
    private var isStarted: Bool, isPassed = false, isHit = false
    private var seq = 0, result = "", bad: [JSONValue] = [], hasJudge = false, peek: JSONValue?
    private var pairs: [[String]] = [], placement: [String: String] = [:], order: [String] = [], text = "", round = 0
    private let bins = ["x", "y", "z"], node = "9004"

    init(_ answer: Answer, limit: Int? = nil, word: String? = nil, isStarted: Bool = false) {
        self.answer = answer; self.limit = limit; self.word = word; self.isStarted = isStarted
    }
    /// 接下来几次读状态、逐项判、整份交依次出的岔子；nil 是那一次没事。
    func fail(_ list: [Fault?]) { faults = list }

    private var kind: String {
        switch answer { case .match: "match"; case .sorting: "sorting"; case .order: "order"; case .spell: "spell" }
    }
    private var done: JSONValue {
        switch answer {
        case .match: return .object(["pairs": .array(pairs.map { JSONValue.array($0.map { JSONValue.string($0) }) })])
        case .sorting: return .object(["placement": .object(placement.mapValues { JSONValue.string($0) })])
        case .order: return .object(["order": .array(order.map { JSONValue.string($0) })])
        case .spell: return .object(["text": .string(text)])
        }
    }
    private var data: JSONValue {
        var out: [String: JSONValue] = ["v": .number(1), "enabled": .bool(false)]
        guard hasJudge else { return .object(out) }
        var judge: [String: JSONValue] = ["nodeId": .string(node), "kind": .string(kind), "seq": .number(Double(seq)), "result": .string(result), "bad": .array(bad), "done": done]
        judge["left"] = limit.map { JSONValue.number(Double(max(0, $0 - tries))) } ?? .null
        judge["peek"] = peek
        if result == "wrong" { judge["text"] = .string("再看看。") }
        out["judges"] = .object([node: .object(judge)])
        if result == "solved", let word { out["words"] = .array([.object(["nodeId": .string(node), "text": .string(word)])]) }
        return .object(out)
    }

    private func next() -> Fault? { faults.isEmpty ? nil : faults.removeFirst() }
    private func early(_ fault: Fault?) -> QZStepReply? {
        switch fault {
        case .dropped?: return .offline
        case .missing?: return .missing
        case let .code(code)?: return .refused(code: code, wait: code == "DR_WAIT" ? 5 : nil)
        case .lost?, nil: return nil
        }
    }

    func start(nodeId: String) async -> QZStepReply { log.append("start"); isStarted = true; return .data(.object([:])) }

    func state(nodeId: String) async -> QZStepReply { log.append("state"); return early(next()) ?? .data(data) }

    func check(nodeId: String, seq asked: Int, payload: JSONValue) async -> QZStepReply {
        log.append("check \(asked)")
        let fault = next()
        if let reply = early(fault) { return reply }
        guard isStarted else { return .refused(code: "DR_ORDER") }
        if asked >= seq, result != "solved" {
            if let limit, tries >= limit { return .refused(code: "DR_ENDED") }
            guard asked == seq else { return .refused(code: "DR_BAD_REQUEST") }
            judge(payload)
        }
        return fault == .lost ? .offline : .data(data)
    }

    private func judge(_ p: JSONValue) {
        hasJudge = true; seq += 1; bad = []; peek = nil
        if p["again"].flag == true { pairs = []; placement = [:]; order = []; text = ""; round = 0; result = ""; isHit = false; return }
        var isSolved = true
        switch answer {
        case let .match(sides):
            let one = p["pair"].texts
            if sides[one[0]] == one[1] { pairs.append(one); isSolved = pairs.count == sides.count } else { bad = one.map { JSONValue.string($0) } }
        case let .sorting(sides):
            let rows = p["rows"].texts, inside = p["in"].texts, bin = bins[round]
            if let id = rows.first(where: { (sides[$0] == bin) != inside.contains($0) }) { bad = [.string(id)] } else {
                for id in inside { placement[id] = bin }
                round += 1; isSolved = round == bins.count - 1
                if isSolved { for id in rows where placement[id] == nil { placement[id] = bins[round] } }
            }
        case let .order(right):
            let list = p["order"].texts
            var seams: [String] = []
            for i in 1..<list.count where right.firstIndex(of: list[i])! != right.firstIndex(of: list[i - 1])! + 1 { seams.append(list[i]) }
            bad = seams.map { JSONValue.string($0) }
            if seams.isEmpty { order = list } else if let word {
                var at: [String: JSONValue] = [:]
                for id in [list[0]] + seams { at[id] = .number(Double(right.firstIndex(of: id)!)) }
                peek = .object(["text": .string(word), "at": .object(at)])
            }
        case let .spell(right):
            let mine = Array(p["text"].text ?? ""), want = Array(right)
            for i in want.indices where i >= mine.count || mine[i] != want[i] { bad.append(.number(Double(i))) }
            if bad.isEmpty { text = right }
        }
        result = bad.isEmpty ? (isSolved ? "solved" : "step") : "wrong"
        if !bad.isEmpty, !isHit { isHit = true; tries += 1 }
    }

    /// 现有接口：对错看交上来的整份和答案一不一样。
    func whole(nodeId: String, request: QZSession.Request, _ write: QZKit.Write) async -> QZStepReply {
        log.append("whole"); ids.append(request.id)
        let fault = next()
        if let reply = early(fault) { return reply }
        guard isStarted else { return .refused(code: "DR_ORDER") }
        let isRight: Bool, name: String
        switch answer {
        case let .match(sides):
            name = "match"
            isRight = Dictionary(uniqueKeysWithValues: (write.payload["pairs"] ?? .null).list.map { ($0.texts[0], $0.texts[1]) }) == sides
        case let .sorting(sides): name = "classify"; isRight = write.payload["placement"] == .object(sides.mapValues { JSONValue.string($0) })
        case let .order(right): name = "sort"; isRight = write.payload["order"] == .array(right.map { JSONValue.string($0) })
        case let .spell(right):
            name = "hangman"
            var slots: [String: JSONValue] = [:]
            for (i, c) in right.enumerated() { slots["\(i)"] = .string(String(c)) }
            isRight = write.payload["slots"] == .object(slots)
        }
        if isRight { isPassed = true } else { tries += 1 }
        let part: JSONValue = .object(["passed": .bool(isPassed), "solved": .bool(isPassed), "attempts": .number(1), "feedback": .string("好。"), "lastFeedback": .string(isPassed ? "好。" : "不对。")])
        return fault == .lost ? .offline : .data(.object(["playKit": .object([name: part])]))
    }
}
