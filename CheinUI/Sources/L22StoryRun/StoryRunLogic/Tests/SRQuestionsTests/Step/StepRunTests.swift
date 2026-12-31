import SRCore
import XCTest
@testable import SRQuestions

/// 和 `Checks/questions/node/Step/cases.json` 同一份考题：一条是一道题从头走的几步，每一步该得到什么都写在里面。
final class StepRunTests: XCTestCase {
    private func root() throws -> JSONValue { try JSONDecoder().decode(JSONValue.self, from: Data(StepCases.json.utf8)) }

    func testEveryScenario() throws {
        let root = try root(), cases = root["scenarios"].list
        XCTAssertGreaterThan(cases.count, 25)
        for c in cases {
            let name = c["name"].text ?? "", kit = try XCTUnwrap(StepText.kit(root, c["kit"].text ?? ""), name)
            var run = QZStepRun(kit: kit, nodeId: "9004", isStarted: c["started"].flag == true)
            for (i, move) in c["moves"].list.enumerated() {
                let got: JSONValue, tag = "\(name) 第 \(i + 1) 步"
                guard case let .object(keys) = move else { XCTFail(tag); continue }
                if keys["open"] != nil {
                    got = StepText.opening(run.open(move["open"] == .null ? nil : StepText.reply(move["open"])))
                } else if keys["ask"] != nil {
                    let a = move["ask"], payload = try XCTUnwrap(StepText.payload(a["payload"]), tag)
                    got = StepText.step(run.ask(QZSession.Request(id: a["id"].text ?? "", questionID: "9004", payload: payload, seq: a["seq"].whole)))
                } else if keys["take"] != nil {
                    let t = move["take"]
                    got = StepText.step(run.take(StepText.reply(t), for: t["id"].text ?? "", now: Double(t["now"].whole ?? 0)))
                } else if keys["again"] != nil {
                    got = StepText.step(run.again())
                } else {
                    let t = move["cleared"]
                    got = StepText.again(run.takeAgain(StepText.reply(t), now: Double(t["now"].whole ?? 0)))
                }
                XCTAssertEqual(got, move["want"], tag)
            }
            let end = c["end"]
            if let left = end["left"].whole { XCTAssertEqual(run.judge?.left, left, name) }
            if let isDone = end["isDone"].flag { XCTAssertEqual(run.isDone, isDone, name) }
            if let isStepwise = end["isStepwise"].flag { XCTAssertEqual(run.isStepwise, isStepwise, name) }
            if let old = end["old"].flag { XCTAssertEqual(run.needsOldScreen, old, name) }
        }
    }

    func testSpellTitleFallsBackInOrder() throws {
        let root = try root()
        guard case let .object(base) = root["kits"]["spell"].list[1] else { return XCTFail("没有选字") }
        for one in root["titles"].list {
            guard case let .object(extra) = one.list[0] else { return XCTFail("题目写坏了") }
            var config = base
            config["title"] = nil
            config.merge(extra) { _, new in new }
            let question = try XCTUnwrap(QZKit("hangman", config: .object(config), id: "9004", fallbackTitle: "站点题干")).question
            if let title = extra["title"]?.text, let prompt = extra["prompt"]?.text, !prompt.allSatisfy(\.isWhitespace), title != prompt {
                XCTAssertEqual(question.title, title)
                XCTAssertEqual(question.lead, one.list[1].text)
            } else {
                XCTAssertEqual(question.title, one.list[1].text)
            }
        }
    }

    func testAStoryStepWithOneOptionIsTaken() throws {
        let kit = try XCTUnwrap(QZKit("branch", config: try root()["lone"], id: "9004"))
        guard case let .story(step) = kit.question.body else { return XCTFail("不是剧情") }
        XCTAssertEqual(step.options.count, 1); XCTAssertEqual(kit.whole(.branch(index: 0, optionID: "a"))?.action, "CHOOSE")
    }

    func testCallsCarryNodeIdAndNoStop() {
        let check = QZStepCall.check(nodeId: "9004", seq: 2, payload: .object(["pair": .array([.string("b"), .string("2")])]))
        XCTAssertEqual(check.method, "POST"); XCTAssertEqual(check.path, "/api/play/check/run/check")
        XCTAssertEqual(check.form, ["nodeId": "9004", "seq": "2", "payload": #"{"pair":["b","2"]}"#])
        let state = QZStepCall.state(nodeId: "9004")
        XCTAssertEqual(state.method, "GET"); XCTAssertEqual(state.path, "/api/play/check/run/state"); XCTAssertEqual(state.form, ["nodeId": "9004"])
    }
}

/// 考题里的写法 ⇄ Swift 的类型。
enum StepText {
    static func kit(_ root: JSONValue, _ name: String) -> QZKit? {
        let pair = root["kits"][name].list
        guard pair.count == 2 else { return nil }
        return QZKit(pair[0].text ?? "", config: pair[1], id: "9004")
    }

    static func reply(_ v: JSONValue) -> QZStepReply {
        if v["offline"].flag == true { return .offline }
        let body: Data
        if case let .string(raw) = v["body"] { body = Data(raw.utf8) } else { body = (try? JSONEncoder().encode(v["body"])) ?? Data() }
        return .read(status: v["status"].whole ?? 0, body: body)
    }

    static func payload(_ p: JSONValue) -> QZPayload? {
        switch p["t"].text ?? "" {
        case "picks": return .picks(p["ids"].texts)
        case "pick": return .pick(index: p["index"].whole ?? -1, optionID: p["id"].text ?? "")
        case "branch": return .branch(index: p["index"].whole ?? -1, optionID: p["id"].text ?? "")
        case "order": return .order(p["ids"].texts)
        case "pairs": return .pairs(p["list"].list.map { QZPair(left: $0.texts[0], right: $0.texts[1]) })
        case "round": return .round(bin: p["bin"].text ?? "", rows: p["rows"].texts, inside: p["inside"].texts)
        case "slots":
            guard case let .object(map) = p["map"] else { return nil }
            var slots: [Int: String] = [:]
            for (key, value) in map { slots[Int(key) ?? -1] = value.text }
            return .slots(slots)
        case "placement":
            guard case let .object(map) = p["map"] else { return nil }
            return .placement(map.compactMapValues { $0.text })
        default: return nil
        }
    }

    private static func strings(_ list: [String]) -> JSONValue { .array(list.map { JSONValue.string($0) }) }
    private static func number(_ n: Int) -> JSONValue { .number(Double(n)) }

    static func payload(_ p: QZPayload) -> JSONValue {
        switch p {
        case let .picks(ids): return .object(["t": .string("picks"), "ids": strings(ids)])
        case let .pick(index, id): return .object(["t": .string("pick"), "index": number(index), "id": .string(id)])
        case let .picks(ids): return .object(["t": .string("picks"), "ids": strings(ids)])
        case let .branch(index, id): return .object(["t": .string("branch"), "index": number(index), "id": .string(id)])
        case let .order(ids): return .object(["t": .string("order"), "ids": strings(ids)])
        case let .pairs(list): return .object(["t": .string("pairs"), "list": .array(list.map { strings([$0.left, $0.right]) })])
        case let .round(bin, rows, inside): return .object(["t": .string("round"), "bin": .string(bin), "rows": strings(rows), "inside": strings(inside)])
        case let .slots(map):
            var out: [String: JSONValue] = [:]
            for (key, value) in map { out["\(key)"] = .string(value) }
            return .object(["t": .string("slots"), "map": .object(out)])
        case let .placement(map): return .object(["t": .string("placement"), "map": .object(map.mapValues { JSONValue.string($0) })])
        }
    }

    /// 只写有东西的字段。
    static func verdict(_ v: QZVerdict) -> JSONValue {
        var out: [String: JSONValue] = ["rule": number(v.rule)]
        switch v.outcome {
        case .right: out["o"] = .string("right")
        case .wrong: out["o"] = .string("wrong")
        case .step: out["o"] = .string("step")
        case .ended: out["o"] = .string("ended")
        case let .next(step): out["o"] = .string("next"); out["step"] = .string(step.id)
        }
        if !v.reply.isEmpty { out["reply"] = .string(v.reply) }
        if let ids = v.wrongIDs { out["wrongIDs"] = strings(ids) }
        if v.cooldown > 0 { out["cooldown"] = .number(v.cooldown) }
        if let seq = v.seq { out["seq"] = number(seq) }
        if let confirmed = v.confirmed { out["confirmed"] = payload(confirmed) }
        if let word = v.word { out["word"] = .string(word) }
        if let peek = v.peek { out["peek"] = .object(["text": .string(peek.text), "at": .object(peek.at.mapValues { number($0) })]) }
        return .object(out)
    }

    static func step(_ s: QZStepRun.Step?) -> JSONValue {
        guard let s else { return .null }
        switch s {
        case .start: return .object(["start": number(1)])
        case let .check(nodeId, seq, payload): return .object(["check": .array([.string(nodeId), number(seq), payload])])
        case let .whole(write, _): return .object(["whole": .array([.string(write.action), .object(write.payload)])])
        case let .done(result):
            switch result {
            case .offline: return .object(["done": .object(["offline": number(1)])])
            case let .refused(retryAt): return .object(["done": .object(["refused": .number(retryAt)])])
            case let .verdict(v): return .object(["done": .object(["verdict": verdict(v)])])
            }
        }
    }

    static func again(_ a: QZStepAgain?) -> JSONValue {
        guard let a else { return .null }
        switch a {
        case let .cleared(judge): return .object(["cleared": number(judge.seq)])
        case let .refused(retryAt): return .object(["refused": .number(retryAt)])
        case .ended: return .object(["ended": number(1)])
        case .offline: return .object(["offline": number(1)])
        }
    }

    static func opening(_ o: QZStepOpening) -> JSONValue {
        var passed = JSONValue.null
        if let v = o.passed { passed = .string(v.outcome == .right ? "right" : "ended") }
        var out: [String: JSONValue] = ["seq": o.judge.map { number($0.seq) } ?? .null, "passed": passed, "missed": .bool(o.missedBefore), "old": .bool(o.needsOldScreen)]
        if case let .order(_, word?) = o.question.body { out["word"] = .string(word) }
        return .object(out)
    }
}
