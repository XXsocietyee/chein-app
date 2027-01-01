import SRCore
import XCTest
@testable import SRQuestions

/// 小程序 `q-shell/contract.js` 的考题逐条搬过来对 `QZKit`、`QZJudge`、`QZPayload`。
/// 期望值由 node 跑小程序的真代码算出来（AcceptStateCases.swift，和 node 用的是同一份）。写着 diff 的是有意不同、写着 todo 的是 App 还没做，都不比。
final class AcceptStateKitTests: XCTestCase {
    private func root() throws -> JSONValue { try JSONDecoder().decode(JSONValue.self, from: Data(AcceptStateCases.json.utf8)) }
    private func string(_ v: JSONValue) -> String { v.text ?? "" }
    private func payload(_ p: JSONValue) -> QZPayload? {
        func ids(_ v: JSONValue) -> [String] { v.list.map { $0.text ?? "" } }
        func map(_ v: JSONValue) -> [String: String] { if case let .object(o) = v { return o.compactMapValues(\.text) }; return [:] }
        switch string(p["t"]) {
        case "pick": return .pick(index: p["index"].whole ?? -1, optionID: string(p["id"]))
        case "picks": return .picks(ids(p["ids"]))
        case "branch": return .branch(index: p["index"].whole ?? -1, optionID: string(p["id"]))
        case "slots": return .slots(Dictionary(uniqueKeysWithValues: map(p["map"]).map { (Int($0.key) ?? -1, $0.value) }))
        case "order": return .order(ids(p["ids"]))
        case "pairs": return .pairs(p["list"].list.map { QZPair(left: ids($0)[0], right: ids($0)[1]) })
        case "placement": return .placement(map(p["map"]))
        case "round": return .round(bin: string(p["bin"]), rows: ids(p["rows"]), inside: ids(p["inside"]))
        default: return nil
        }
    }
    private func kit(_ c: JSONValue) -> QZKit? { QZKit(string(c["kit"]), config: c["config"], id: "3", title: string(c["title"])) }
    private func rows(_ items: [QZItem]) -> JSONValue { .array(items.map { .array([.string($0.id), .string($0.text)]) }) }
    private func face(_ b: QZBody) -> JSONValue {
        switch b {
        case let .choice(o), let .image(o), let .order(o, _): return .object(["items": rows(o)])
        case let .spell(slots, pool): return .object(["slots": .array(slots.map { .array([.number(Double($0.index)), .string($0.kind.rawValue), .string($0.char)]) }), "pool": .array(pool.map(JSONValue.string))])
        case let .match(l, r): return .object(["left": rows(l), "right": rows(r)])
        case let .sorting(b, i): return .object(["bins": rows(b), "items": rows(i)])
        case let .story(s): return .object(["step": .string(s.id), "text": .string(s.text), "options": rows(s.options)])
        }
    }
    private func face(_ q: QZQuestion) -> JSONValue {
        guard let t = q.table, case let .object(o) = face(q.body) else { return face(q.body) }
        let table: [String: JSONValue] = [
            "columns": .array(t.columns.map(JSONValue.string)),
            "rows": .array(t.rows.map { .object(["id": .string($0.id), "cells": .array($0.cells.map(JSONValue.string))]) }),
            "rules": .array(t.rules.map { .object(["k": .string($0.k), "t": .string($0.t)]) }),
        ]
        return .object(o.merging(["table": .object(table)]) { a, _ in a })
    }
    private func write(_ w: QZKit.Write?) -> JSONValue { w.map { .object(["action": .string($0.action), "payload": .object($0.payload)]) } ?? .null }

    func testQuestionsAndWhatIsSentMatchTheMiniProgram() throws {
        let cases = try root()["kits"].list; XCTAssertGreaterThan(cases.count, 30)
        for c in cases where c["diff"] == .null && c["todo"] == .null {
            let name = string(c["name"]), want = c["want"], made = kit(c)
            if c["ended"].flag == true { XCTAssertEqual(made?.passed?.outcome, .ended, name); continue }
            XCTAssertEqual(made?.question.body.kind.rawValue, want["kind"].text, name)
            guard let made else { continue }
            XCTAssertEqual(made.question.title, string(want["title"]), name); XCTAssertEqual(face(made.question), want["face"], name)
            for (ask, w) in zip(c["ask"].list, want["writes"].list) { let p = try XCTUnwrap(payload(ask)); XCTAssertEqual(write(made.whole(p)), w, name + " \(p)") }
        }
    }
    func testReceiptsMatchTheMiniProgram() throws {
        for c in try root()["receipts"].list where c["diff"] == .null {
            let v = QZKit.verdict(c["config"]), want = c["want"], name = string(c["name"])
            guard let v else { XCTAssertEqual(want, .null, name); continue }
            XCTAssertEqual(v.outcome == .right ? "right" : v.outcome == .ended ? "over" : "wrong", string(want["outcome"]), name); XCTAssertEqual(v.reply, string(want["reply"]), name); XCTAssertEqual(v.rule, want["rule"].whole, name)
            if v.outcome == .wrong { XCTAssertEqual(v.cooldown, Double(want["cooldown"].whole ?? -1), name) }
        }
    }
    func testStepByStepJudgingMatchesTheMiniProgram() throws {
        for c in try root()["judges"].list {
            let name = string(c["name"]), made = try XCTUnwrap(kit(c), name); var s = QZSession(question: made.question); s.entered()
            for (i, (ask, want)) in zip(c["steps"].list, c["want"].list).enumerated() {
                let tag = "\(name) 第 \(i + 1) 步", p = try XCTUnwrap(payload(ask), tag), body = s.question.body, r = try XCTUnwrap(s.submit(p, now: 0, id: "\(i)"), tag)
                XCTAssertEqual(r.seq, i, tag); XCTAssertEqual(p.check(for: body), want["payload"], tag)
                let judge = try JSONDecoder().decode(QZJudge.self, from: JSONEncoder().encode(want["judge"])), v = try XCTUnwrap(judge.verdict(for: body), tag), outcome = v.outcome == .right ? "right" : v.outcome == .step ? "step" : "wrong"
                XCTAssertEqual(outcome, string(want["outcome"]), tag)
                // 连线：小程序只留左边那个，App 两个都带着，第一个要一样
                if v.outcome == .wrong { let mine = v.wrongIDs ?? []; XCTAssertEqual(body.kind == .match ? Array(mine.prefix(1)) : mine, want["wrong"].list.compactMap(\.text), tag) }
                XCTAssertTrue(s.receive(v, for: "\(i)", now: 0), tag); s.touched()
                if want["final"] != .null { XCTAssertEqual(write(s.final.flatMap { made.whole($0.payload) }), want["final"], tag) }
            }
        }
    }
    func testPayloadsAreFieldByFieldTheSameAsTheSixComponents() throws {
        for c in try root()["payloads"].list where c["typed"].flag != true {
            let p = try XCTUnwrap(payload(c["app"])), data = try JSONSerialization.data(withJSONObject: p.json), mine = try JSONDecoder().decode(JSONValue.self, from: data)
            XCTAssertEqual(mine, c["detail"], string(c["at"]))
        }
    }
}
