import XCTest
@testable import SRCore
@testable import SRSamples

/// 三端共用的考题，一条不少。
final class SharedCasesTests: XCTestCase {
    typealias Row = [String: JSONValue]
    static let cases: Row = {
        let url = Bundle.module.url(forResource: "dice-run-cases", withExtension: "json")!
        return try! JSONDecoder().decode(Row.self, from: Data(contentsOf: url))
    }()
    func rows(_ name: String) -> [Row] { Self.cases[name]!.array.map(\.object) }

    func testSuggest() {
        for c in rows("suggest") {
            XCTAssertEqual(RunRules.base(c["n"]!.int), c["base"]!.int)
            XCTAssertEqual(RunRules.suggest(c["base"]!.int), c["suggest"]!.stats, "n=\(c["n"]!.int)")
        }
    }
    func testPoints() {
        for c in rows("points") {
            // 小数在 Swift 里进不来，界面也分不出来
            let whole = c["points"]!.object.values.allSatisfy { $0.double == $0.double.rounded() }
            XCTAssertEqual(whole && RunRules.pointsOk(c["points"]!.stats, total: c["base"]!.int), c["ok"] == .bool(true), c["id"]!.string)
        }
    }
    func testBonus() {
        for c in rows("bonus") {
            let list = RunRules.bonus(RollSpot(rawValue: c["at"]!.string)!, hp: c["hp"]!.int, deeds: c["deeds"]!.array.map(\.int), startOk: c["startOk"] == .bool(true), sideDone: c["sideDone"] == .bool(true))
            XCTAssertEqual(list.json, c["list"], c["id"]!.string)
            XCTAssertEqual(list.reduce(0) { $0 + $1.n }, c["sum"]!.int, c["id"]!.string)
        }
    }
    func testJudge() {
        for c in rows("judge") {
            let v = RunRules.judge(n: c["n"]!.int, need: c["need"]!.int, plus: c["plus"]!.int, luck: c["luck"]!.int), want = c["want"]!.object
            XCTAssertEqual(v, .init(total: want["total"]!.int, ok: want["ok"] == .bool(true), crit: want["crit"] == .bool(true), lucky: want["lucky"] == .bool(true)), c["id"]!.string)
        }
    }

    func testFlows() throws {
        for flow in rows("flows") {
            var local = LocalRun(config(flow)), dice = flow["dice"]!.array.map(\.int)
            for (i, s) in flow["steps"]!.array.map(\.object).enumerated() {
                let tag = "\(flow["id"]!.string) 第 \(i + 1) 步 \(s["op"]!.string)", before = local.run
                var code: String?
                do { try play(s, &local) { dice.removeFirst() } } catch RunFailure.refused(let c, _) { code = c }
                XCTAssertEqual(code, s["error"]?.string, tag)
                if s["same"] == .bool(true) || code != nil { XCTAssertEqual(local.run, before, tag) }
                var got = local.run.json.object
                // 考题只数看过几条
                if let side = local.run.side, case .object(var o)? = got["side"] { o["hints"] = .number(Double(side.hints.count)); got["side"] = .object(o) }
                got["good"] = local.run.end.flatMap { $0.final ? .bool($0.ok) : nil }
                for (key, want) in s["want"]?.object ?? [:] { XCTAssertTrue((got[key] ?? .null).covers(want), "\(tag)：\(key) 应是 \(want)，得到 \(got[key] ?? .null)") }
            }
            XCTAssertEqual(dice, [], "\(flow["id"]!.string)：点数没用完")
        }
    }

    private func play(_ s: Row, _ local: inout LocalRun, _ dice: () -> Int) throws {
        // 别人的局由服务器按登录身份拒绝，手机上没有对应的规则可测
        if s["by"] != nil { throw RunFailure.refused(code: "DR_NOT_YOURS", message: "") }
        let spot = s["at"].map { RollSpot(rawValue: $0.string) ?? .start } ?? .start, stop = s["stop"]?.int ?? 0, kind = s["kind"]?.string ?? ""
        switch s["op"]!.string {
        case "start": try local.step(.start(pet: s["pet"].flatMap { Pet(rawValue: $0.string) } ?? .peng), dice: dice)
        case "points": try local.step(.points(JSONValue.object(s).stats), dice: dice)
        case "roll": try local.step(.roll(spot), dice: dice)
        case "reroll": try local.step(.reroll(spot), dice: dice)
        case "accept": try local.step(.accept(spot), dice: dice)
        case "heal": try local.step(.heal(what: s["what"]!.string, seq: s["seq"]!.int), dice: dice)
        case "deed": try local.deed(stop: stop, hint: s["hint"] == .bool(true))
        case "side": try local.side(seq: s["seq"]!.int, right: s["right"] == .bool(true), kind: kind)
        case "wrong": try local.wrong(stop: stop, kind: kind)
        case "stop": try local.arrive(stop: stop, kind: kind, clean: s["clean"] == .bool(true), skip: s["skip"] == .bool(true), next: s["next"]?.int, over: s["over"] == .bool(true))
        case "check": try local.check(stop: stop, seq: s["seq"]!.int, kind: kind, answer: s["answer"]!, payload: .object(s))
        case "hint": try local.hint(stop: stop, seq: s["seq"]!.int, left: s["hint"] == .bool(true))
        case "look": try local.look(stop: stop)
        case "item":
            guard let what = RunAct.ItemDo(rawValue: s["do"]!.string) else { throw RunFailure.refused(code: "DR_BAD_REQUEST", message: "") }
            try local.step(.item(stop: stop, what, asked: s["from"]?.string == "ask"), dice: dice)
        case "ask": try local.step(.ask(stop: stop, i: s["i"]!.int), dice: dice)
        default: XCTFail("不认识的一步 \(s)")
        }
    }

    private func config(_ flow: Row) -> LocalRun.Config {
        var c = LocalRun.Config(); c.stops = flow["stops"]!.int
        for (key, v) in flow["config"]!.object {
            switch key {
            case "startNeed": c.startNeed = v.int
            case "midNeed": c.midNeed = v.int
            case "endNeed": c.endNeed = v.int
            case "afterStop": c.afterStop = v.int
            case "heal": c.healHp = v.object["hp"]!.int; c.healSta = v.object["sta"]!.int
            case "hasClue": c.hasClue = v == .bool(true)
            case "hasSide": c.hasSide = v == .bool(true)
            case "hasSideQuestion": c.hasSideQuestion = v == .bool(true)
            case "staStops": c.staStops = v.array.map(\.int)
            case "luckStops": c.luckStops = v.array.map(\.int)
            case "itemStops": c.itemStops = v.array.map(\.int)
            case "safeStops": c.safeStops = v.array.map(\.int)
            case "sideHints": c.sideHints = (0..<v.int).map { "提示\($0 + 1)" }
            case "quietStops": c.quietStops = v.array.map(\.int)
            case "petPaper": c.petPaper = v.string
            case "petStops": c.pets = Dictionary(uniqueKeysWithValues: v.object.map { key, one in
                var leg = one.object, gives: [Int: RunItem] = [:]
                leg["stop"] = .number(Double(key)!)
                for (i, line) in (one.object["ask"]?.object["items"]?.array ?? []).enumerated() {
                    guard let give = line.object["give"]?.object else { continue }
                    gives[i] = RunItem(stop: 0, id: give["id"]!.string, in: .bag, name: give["name"]!.string, stat: give["stat"].flatMap { StatKind(rawValue: $0.string) }, d: give["d"]?.int ?? 0)
                }
                return (Int(key)!, (leg: try! JSONDecoder().decode(RunState.Leg.self, from: JSONEncoder().encode(JSONValue.object(leg))), gives: gives))
            })
            default: XCTFail("考题多了一项配置 \(key)")
            }
        }
        return c
    }
}

extension JSONValue {
    var object: [String: JSONValue] { if case .object(let v) = self { v } else { [:] } }
    var array: [JSONValue] { if case .array(let v) = self { v } else { [] } }
    var string: String { if case .string(let v) = self { v } else { "" } }
    var double: Double { if case .number(let v) = self { v } else { .nan } }
    var int: Int { Int(double) }
    var stats: RunStats { RunStats(hp: object["hp"]!.int, sta: object["sta"]!.int, luck: object["luck"]!.int) }
    /// want 只写要核对的字段；null 和没有这个字段是一回事。
    func covers(_ want: JSONValue) -> Bool {
        if case .array(let w) = want, case .array(let mine) = self { return w.count == mine.count && zip(mine, w).allSatisfy { $0.covers($1) } }
        guard case .object(let w) = want, case .object(let mine) = self else { return self == want }
        return w.allSatisfy { (mine[$0.key] ?? .null).covers($0.value) }
    }
}
extension Encodable {
    var json: JSONValue { try! JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(self)) }
}
