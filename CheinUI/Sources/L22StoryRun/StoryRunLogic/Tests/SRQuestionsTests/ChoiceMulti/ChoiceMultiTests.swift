import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 多选。手势和每一帧的期望值由 node 跑小程序的真代码算出来（ChoiceMultiCases.swift）；外壳那一段走真的 `QZShell`。
final class ChoiceMultiTests: XCTestCase {
    private let dt = 1.0 / 64
    private let gauge: QZChoiceBambooLayout.Measure = { text, font in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1) * font.size } }
    private let wide: QZChoiceDotLayout.Measure = { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1) * size } }
    private let texts = ["那盘录音带", "一只旧手套", "半张末班船票", "登记簿"]

    private func root() throws -> JSONValue { try JSONDecoder().decode(JSONValue.self, from: Data(ChoiceMultiCases.json.utf8)) }
    private func number(_ v: JSONValue) -> Double { if case let .number(n) = v { n } else { .nan } }
    private func question(_ list: [String]? = nil) -> QZQuestion {
        var q = QZQuestion(id: "multi", title: "这几件里，哪些真的是她落下的？", body: .choice((list ?? texts).enumerated().map { QZItem(id: "o\($0.offset)", text: $0.element) }))
        q.isMulti = true
        return q
    }
    private func bamboo(_ list: [String], _ look: Look, reduced: Bool = false, on: [Int] = [], context: QZContext? = nil) -> (stack: QZChoiceBambooMulti, layout: QZChoiceBambooLayout) {
        let layout = QZChoiceBambooLayout(texts: list, context: context ?? QZContext(look: look, top: 150, bottom: 800), isMulti: true, measure: gauge)
        return (QZChoiceBambooMulti(layout: layout, look: look, reduced: reduced, on: on), layout)
    }

    // MARK: 和小程序逐帧比

    /// 小程序那边前后各两格都没动，才算停稳。
    private func rests(_ wanted: [JSONValue], _ k: Int) -> Bool {
        guard k >= 2, k + 1 < wanted.count else { return false }
        let n = wanted[k]["num"].list.map(number)
        return [k - 2, k - 1, k + 1].allSatisfy { i in
            let m = wanted[i]["num"].list.map(number)
            return m.count == n.count && zip(m, n).allSatisfy { abs($0 - $1) < 0.002 } && wanted[i]["stage"].text == wanted[k]["stage"].text && wanted[i]["state"].text == wanted[k]["state"].text
        }
    }

    func testBambooRestsLikeTheMiniProgram() throws {
        let cases = try root()["bamboo"].list
        XCTAssertGreaterThan(cases.count, 20)
        var rested = 0
        for c in cases {
            let look = try XCTUnwrap(Look(rawValue: c["look"].text ?? "")), name = "竹简 \(look) \(c["name"].text ?? "")", made = bamboo(c["texts"].texts, look)
            var s = made.stack
            // 排字用的字宽和小程序那边一样，每一根的位置也要一样
            for (slat, want) in zip(made.layout.slats, c["rows"].list) {
                XCTAssertEqual(slat.top, number(want["top"]), accuracy: 0.001, name)
                XCTAssertEqual(slat.extent, number(want["extent"]), accuracy: 0.001, name)
            }
            var frames: [QZChoiceBambooMulti] = [], said: [String] = [], from = (x: 0.0, y: 0.0)
            func note() {
                for cue in s.takeCues() {
                    switch cue {
                    case .touch: said.append("touch")
                    case .snap: said.append("snap")
                    case .changed: said.append("changed")
                    case let .submit(list): said.append("submit:" + list.map(String.init).joined(separator: ","))
                    case .crushed: said.append("crushed")
                    case .won: said.append("won")
                    case .settled: said.append("settled")
                    }
                }
            }
            func tick() { s.step(dt); note(); frames.append(s) }
            func down(_ i: Int) { from = (200, s.slats[i].top + s.slats[i].height / 2); s.down(x: from.x, y: from.y); note() }
            var skips = false
            for step in c["steps"].list {
                guard case let .array(a) = step, let kind = a.first?.text else { return XCTFail(name) }
                let first = a.count > 1 ? number(a[1]) : 0
                switch kind {
                case "run": for _ in 0..<Int((first * 64).rounded()) { tick() }
                case "tap": down(Int(first)); tick(); tick(); s.up()
                case "drag", "hold":
                    let x = number(a[2]), y = a.count > 3 ? number(a[3]) : 0
                    down(Int(first))
                    for i in 1...8 { s.move(x: from.x + x * Double(i) / 8, y: from.y + y * Double(i) / 8); tick() }
                    if kind == "drag" { s.up() }
                case "up": s.up()
                case "cancel": s.up(cancelled: true)
                case "go": s.submit()
                case "right": s.receive(QZVerdict(.right))
                case "wrong": s.receive(QZVerdict(.wrong))
                case "ended": s.receive(QZVerdict(.ended))
                case "refused": s.release()
                // 没送到时外壳锁着，和小程序的「重试」不是同一条路；示范由外壳催，这里自己数。都另外测
                default: skips = true
                }
                note()
                if skips { break }
            }
            if skips { continue }
            XCTAssertEqual(said, c["cues"].list.map { $0.text ?? "" }, name)
            let wanted = c["want"].list
            for (k, want) in wanted.enumerated() where k * 12 + 11 < frames.count {
                let f = frames[k * 12 + 11], n = want["num"].list.map(number), tag = "\(name) 第 \(k * 12 + 11) 帧"
                XCTAssertEqual("\(f.stage)", want["stage"].text, tag)
                XCTAssertEqual(f.button, want["button"].text ?? "", tag)
                var mine = [f.shown, f.glow, f.dust, f.jaws.upper, f.jaws.lower]
                for s in f.slats { mine += [s.top, s.height, s.pull, 0, s.fail, s.win, s.squash] }
                XCTAssertEqual(mine.count, n.count, tag)
                // 弹簧换成不过头的（业主 12-24），走着的时候不再和旧的一样；停稳以后落在同一处
                guard rests(wanted, k), f.stage != .hold else { continue }
                rested += 1
                for (a, b) in zip(mine, n) { XCTAssertEqual(a, b, accuracy: 0.05, tag) }
            }
        }
        XCTAssertGreaterThanOrEqual(rested, 19, "小程序那份里停稳的有 19 格，都要比到")
    }

    // MARK: 竹简

    func testBambooKeepsThePicksWhenNothingWasDelivered() {
        var s = bamboo(texts, .paper).stack
        for _ in 0..<200 { s.step(dt) }
        s.toggle(0); s.toggle(2); XCTAssertEqual(s.button, "提交")
        s.submit(); XCTAssertEqual(s.button, ""); XCTAssertTrue(s.isWaiting)
        for _ in 0..<64 { s.step(dt) }
        s.setUnsent(true); s.toggle(1); XCTAssertEqual(s.picks, [0, 2], "没送到时锁着，等外壳重交同一份")
        for _ in 0..<64 { s.step(dt) }
        s.setUnsent(false); s.receive(QZVerdict(.right)); _ = s.takeCues(); s.step(dt)
        XCTAssertEqual(s.stage, .hold, "重交以后从头绷起")
        for _ in 0..<64 * 3 { s.step(dt) }
        XCTAssertEqual(s.stage, .done); XCTAssertEqual(s.picks, [0, 2])
        s = bamboo(texts, .paper, on: [1, 3]).stack; s.submit(); s.release()
        XCTAssertEqual(s.picks, [1, 3]); XCTAssertEqual(s.button, "重试")
    }

    func testReducedMotionGoesStraightToEveryResult() {
        for look in [Look.paper, .cyber] {
            var s = bamboo(texts, look, reduced: true).stack
            s.step(dt); XCTAssertEqual(s.slats.map(\.squash), [0, 0, 0, 0])
            s.toggle(1); s.step(dt); XCTAssertEqual(s.slats[1].pull, 1)
            s.submit(); s.receive(QZVerdict(.wrong)); for _ in 0..<20 { s.step(dt) }
            XCTAssertEqual(s.stage, .open); XCTAssertEqual(s.picks, []); XCTAssertEqual(s.slats[1].fail, 0)
            s.toggle(0); s.submit(); s.receive(QZVerdict(.right)); for _ in 0..<64 { s.step(dt) }
            XCTAssertEqual(s.stage, .done); XCTAssertTrue(s.takeCues().contains(.settled))
            for _ in 0..<640 { s.step(dt) }
            XCTAssertTrue(s.isStopped)
        }
    }

    func testShaderNumbersCarryThePull() {
        let made = bamboo(texts, .cyber, on: [1]), context = QZContext(look: .cyber, top: 150, bottom: 800)
        let map = QZChoiceBambooMap(layout: made.layout, context: context, left: QZChoiceBambooMulti.left), u = made.stack.values(made.layout, map: map, light: false)
        XCTAssertEqual(u.count, QZChoiceBambooFrame.count)
        XCTAssertEqual(Array(u[88..<92]), [0, 60, 0, 0]); XCTAssertEqual(u[2], 44); XCTAssertEqual(u[4], 692); XCTAssertEqual(u[16], 96)
    }

    func testBambooStaysAboveTheButtonOnEveryScreen() {
        guard case let .choice(items) = QZSamples.longest(.choice).body else { return XCTFail() }
        for (w, h, top, foot) in [(375.0, 667.0, 228.0, 20.0), (375, 812, 262, 44), (393, 852, 271, 44), (402, 874, 274, 44), (440, 956, 266, 44)] {
            let context = QZContext(look: .paper, width: w, top: top, bottom: h - foot)
            for list in [items.map(\.text), texts] {
                let l = bamboo(list, .paper, context: context).layout, first = l.slats[0], last = l.slats[l.slats.count - 1]
                XCTAssertGreaterThanOrEqual(first.top - 16, top + 44 - 0.01); XCTAssertLessThanOrEqual(last.top + last.extent + 16, h - foot - 52 - 12 + 0.01)
                for s in l.slats { XCTAssertGreaterThanOrEqual(s.extent, 43.9, "\(w)×\(h)"); XCTAssertLessThanOrEqual(s.height, s.extent + 0.01) }
                for words in [21.75, 65.25, 108.75] {
                    let a = first.top - 16, b = last.top + last.extent + 16, y = QZChoiceBambooMultiYield.target(top: a, bottom: b, message: words, context: context)
                    XCTAssertGreaterThanOrEqual(a + y.y, top + 10 + words, "\(w)×\(h) 话压着竹简"); XCTAssertLessThanOrEqual(a + y.y + (b - a) * y.scale, h - foot - 52, "\(w)×\(h) 压着按钮")
                    XCTAssertEqual(y.inside(a + y.y + 30 * y.scale, top: a), a + 30, accuracy: 0.001)
                }
            }
        }
    }

    // MARK: 句号

    private func desk(_ look: Look = .stardust, on: [Int] = [], reduced: Bool = false) -> QZChoiceDotDesk {
        let q = question(), context = QZContext(look: look, reduced: reduced, top: 122, bottom: 804)
        guard case let .choice(items) = q.body else { fatalError() }
        let layout = QZChoiceDotLayout(title: q.title, options: items.map(\.text), context: context, isMulti: true, measure: wide)
        return QZChoiceDotDesk(options: items, many: on, layout: layout, context: context)
    }
    @discardableResult private func run(_ d: inout QZChoiceDotDesk, _ seconds: Double) -> [QZEvent] {
        var out: [QZEvent] = []
        for _ in 0..<Int((seconds * 64).rounded()) { out += d.tick(dt) }
        return out
    }
    private func tap(_ d: inout QZChoiceDotDesk, _ i: Int) -> [QZEvent] {
        let o = d.spot(i)
        return d.down(x: o.x, y: o.y, phase: .playing) + d.up()
    }

    func testDotsRestLikeTheMiniProgram() throws {
        let cases = try root()["dots"].list
        XCTAssertGreaterThan(cases.count, 20)
        var rested = 0
        for c in cases {
            let look = try XCTUnwrap(Look(rawValue: c["look"].text ?? "")), name = "句号 \(look) \(c["name"].text ?? "")"
            // 起手时两边都已经能玩、弹簧停稳
            var d = desk(look)
            while d.ring.stage == .enter { _ = d.tick(dt) }
            var frames: [(QZChoiceDotRing, String)] = [], skips = false, from = (x: 0.0, y: 0.0)
            func tick() { _ = d.tick(dt); frames.append((d.ring, d.button(.playing))) }
            func down(_ i: Int) { let o = d.spot(i); from = (o.x, o.y); _ = d.down(x: o.x, y: o.y, phase: .playing) }
            for step in c["steps"].list {
                guard case let .array(a) = step, let kind = a.first?.text else { return XCTFail(name) }
                let first = a.count > 1 ? number(a[1]) : 0
                switch kind {
                case "run": for _ in 0..<Int((first * 64).rounded()) { tick() }
                case "tap": down(Int(first)); tick(); tick(); _ = d.up()
                case "drag", "hold":
                    let x = number(a[2]), y = a.count > 3 ? number(a[3]) : 0
                    down(Int(first))
                    for i in 1...8 { _ = d.move(x: from.x + x * Double(i) / 8, y: from.y + y * Double(i) / 8); tick() }
                    if kind == "drag" { _ = d.up() }
                case "up": _ = d.up()
                case "cancel": _ = d.up(cancelled: true)
                case "go": _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0)
                case "right": _ = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
                case "wrong": _ = d.sync(phase: .wrong(QZVerdict(.wrong, reply: "有一样不是她的。")), refusals: 0)
                case "ended": _ = d.sync(phase: .ended(QZVerdict(.ended, reply: "有一样不是她的。")), refusals: 0)
                case "refused": _ = d.sync(phase: .playing, refusals: 0)
                default: skips = true
                }
                if skips { break }
            }
            if skips { continue }
            let wanted = c["want"].list
            for (k, want) in wanted.enumerated() where k * 12 + 11 < frames.count {
                let (ring, button) = frames[k * 12 + 11], n = want["num"].list.map(number), many = try XCTUnwrap(ring.many), tag = "\(name) 第 \(k * 12 + 11) 帧"
                XCTAssertEqual("\(many.state)", want["state"].text, tag); XCTAssertEqual(button, want["button"].text ?? "", tag)
                guard many.state != .gone, many.state != .hold, rests(wanted, k) else { continue }
                rested += 1
                for i in many.lit.indices {
                    XCTAssertEqual(many.lit[i], n[2 + i * 4], accuracy: 0.0001, tag)
                    let o = ring.place(i)
                    XCTAssertEqual(o.x, n[3 + i * 4], accuracy: 0.3, tag); XCTAssertEqual(o.y, n[4 + i * 4], accuracy: 0.3, tag); XCTAssertEqual(o.r, n[5 + i * 4], accuracy: 0.3, tag)
                }
            }
        }
        XCTAssertGreaterThanOrEqual(rested, 6, "小程序那份里停稳的有 6 格，都要比到")
    }

    func testDotsSendIdsInOrderAndMergeIntoOne() {
        for look in [Look.stardust, .survival] {
            var d = desk(look); run(&d, 2.2)
            XCTAssertTrue(tap(&d, 2).contains(.feel(.snap))); run(&d, 0.3); _ = tap(&d, 0); run(&d, 0.5)
            XCTAssertEqual(d.button(.playing), "提交")
            XCTAssertTrue(d.submit(phase: .playing).contains(.submit(.picks(["o0", "o2"]))))
            _ = d.sync(phase: .sending, refusals: 0); run(&d, 2); XCTAssertEqual(d.ring.many?.state, .hold); XCTAssertEqual(d.button(.sending), "")
            _ = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
            let events = run(&d, 5)
            XCTAssertTrue(events.contains(.feel(.right))); XCTAssertEqual(events.filter { $0 == .settled }.count, 1); XCTAssertTrue(d.isStopped)
            XCTAssertEqual(d.seal?.text.lines.joined(), "那盘录音带、半张末班船票")
        }
    }

    func testDotsForgetThePicksWhenWrongAndNeverSayWhich() {
        var d = desk(); run(&d, 2.2); _ = tap(&d, 0); run(&d, 0.4); _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0)
        _ = d.sync(phase: .wrong(QZVerdict(.wrong)), refusals: 0); let events = run(&d, 3)
        XCTAssertTrue(events.contains(.feel(.wrong))); XCTAssertEqual(d.picks, []); XCTAssertEqual(d.misses, []); XCTAssertEqual(d.ring.alive.count, 4, "一颗都不退场")
        XCTAssertEqual(d.ring.head.note?.lines.joined(), QZKit.multiReply); XCTAssertEqual(d.button(.playing), "")
        XCTAssertFalse(QZChoiceDotVoice.all(d, options: [QZItem(id: "o0", text: "那盘录音带")], phase: .playing).contains { $0.value.contains("不对") })
    }

    func testDotsKeepThePicksWhenNothingWasDelivered() {
        var d = desk(on: [1, 3]); run(&d, 2.2); XCTAssertEqual(d.button(.playing), "提交", "上次亮着的还亮着")
        _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0); run(&d, 1); _ = d.sync(phase: .unsent, refusals: 0)
        XCTAssertTrue(d.isUnsent); XCTAssertEqual(tap(&d, 0), []); XCTAssertEqual(d.picks, [1, 3])
        _ = d.sync(phase: .playing, refusals: 1); XCTAssertEqual(d.button(.playing), "重试"); XCTAssertEqual(d.picks, [1, 3])
        _ = tap(&d, 1); XCTAssertEqual(d.button(.playing), "提交", "灭掉一颗就不算重试了")
        // 换了屏幕宽，亮着的还亮着
        let c = QZContext(look: .stardust, width: 440, top: 122, bottom: 916), next = QZChoiceDotLayout(title: "哪些？", options: texts, context: c, isMulti: true, measure: wide)
        d.refit(next, context: c); XCTAssertEqual(d.picks, [3])
    }

    func testDotsWithReducedMotion() {
        var d = desk(reduced: true); _ = d.tick(dt); XCTAssertEqual(tap(&d, 0).filter { $0 == .feel(.snap) }.count, 1); XCTAssertEqual(d.ring.many?.lit[0], 1)
        _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0); _ = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
        XCTAssertTrue(run(&d, 1).contains(.settled))
    }

    // MARK: 外壳

    func testShellBringsThePicksBackAndResendsTheSameOne() throws {
        let q = question()
        var a = QZShell(question: q, scope: "局", entrance: false)
        XCTAssertEqual(a.handle(.submit(.pick(index: 0, optionID: "o0")), now: 0, id: "x"), [], "多选不收单个")
        let effects = a.handle(.submit(.picks(["o0", "o2"])), now: 0, id: "a")
        guard case let .save(saved)? = effects.first else { return XCTFail() }
        let kept = try JSONDecoder().decode(QZSavedRequest.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(kept.payload, .picks(["o0", "o2"]))
        var b = QZShell(question: q, scope: "局", saved: kept)
        XCTAssertEqual(b.phase, .unsent); XCTAssertEqual(b.lastPicks, ["o0", "o2"]); XCTAssertNil(b.lastPick)
        XCTAssertEqual(q.multiStart(sent: b.lastPicks, draft: ["o1"]), [0, 2])
        guard case let .send(request)? = b.resend().first else { return XCTFail() }
        XCTAssertEqual(request.id, "a"); XCTAssertEqual(request.payload, .picks(["o0", "o2"]))
        _ = b.receive(.verdict(QZVerdict(.wrong, reply: "有一样不是她的。")), for: "a", now: 10)
        XCTAssertEqual(b.feedback(10), ""); XCTAssertEqual(b.feedback(11.2), "有一样不是她的。", "多选的回应写在题面底下"); XCTAssertEqual(b.lastPicks, ["o0", "o2"])
    }

    func testDraftBelongsToOneRunAndOneQuestion() throws {
        let q = question(); var d = QZMultiDraft()
        XCTAssertTrue(d.set(["o2", "o0"], scope: "甲", questionID: q.id)); XCTAssertFalse(d.set(["o2", "o0"], scope: "甲", questionID: q.id))
        let back = try JSONDecoder().decode(QZMultiDraft.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(back.picks(scope: "甲", question: q), ["o0", "o2"]); XCTAssertEqual(back.picks(scope: "乙", question: q), [])
        XCTAssertEqual(back.picks(scope: "甲", question: question(["别的", "题"])), ["o0"], "题改过，没有的那项不要")
        XCTAssertTrue(d.set([], scope: "甲", questionID: q.id)); XCTAssertEqual(d, QZMultiDraft())
        for i in 0..<30 { _ = d.set(["o1"], scope: "\(i)", questionID: q.id) }
        XCTAssertEqual(d.picks(scope: "0", question: q), []); XCTAssertEqual(d.picks(scope: "29", question: q), ["o1"])
    }

    func testWhatIsWrittenBackIntoTheStory() {
        let q = question()
        XCTAssertEqual(q.chosen(.picks(["o2", "o0"])), "那盘录音带、半张末班船票"); XCTAssertNil(q.chosen(.picks(["x"])))
        XCTAssertEqual(QZChoiceMultiPet.cue(QZChoiceBambooPet.cue).wrong.last, "再挑一遍，我陪你。")
    }
}
