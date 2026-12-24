import Foundation
import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 外壳配合圆形句号：换底色、状态栏、上面那一行，还有找回来的那一项、空回应、收不收得下。
final class QuestionShellCoverTests: XCTestCase {
    private struct Cases: Decodable {
        struct Bar: Decodable { var ground: UInt32, light: Bool, flip: Bool }
        struct Cover: Decodable { var enterAt: Double, burstAt: Double, backAt: Double, pages: [Int?], bars: [Bar], hint: [Double], titleTop: Double }
        var cover: Cover
    }
    private func cases() throws -> Cases.Cover { try JSONDecoder().decode(Cases.self, from: Data(ShellCases.json.utf8)).cover }
    private let measure: QZChoiceDotLayout.Measure = { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } }
    private let slatMeasure: QZChoiceBambooLayout.Measure = { text, font in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * font.size } }

    // MARK: 颜色

    func testOnlyTheDotCoversTheScreen() {
        for kind in QZKind.allCases {
            for look in Look.allCases {
                XCTAssertEqual(QZShell.isCovered(QZSamples.short(kind), look), kind == .choice && (look == .stardust || look == .survival), "\(kind) \(look)")
            }
        }
    }

    func testPagesFollowThePrototype() throws {
        let want = try cases()
        XCTAssertEqual(QZShellTint.enterAt, want.enterAt); XCTAssertEqual(QZShellTint.burstAt, want.burstAt); XCTAssertEqual(want.pages, [0, 1, nil])
        var tint = QZShellTint()
        let enter = try XCTUnwrap(tint.opened(skips: false))
        XCTAssertNil(tint.page, "句号还没胀开，先是主题的颜色"); XCTAssertEqual(enter.after, want.enterAt)
        tint.due(enter); XCTAssertEqual(tint.page, 0)
        XCTAssertNil(tint.heard(.feel(.tick))); XCTAssertNil(tint.heard(.feel(.wrong))); XCTAssertEqual(tint.page, 0, "答错不换底")
        let burst = try XCTUnwrap(tint.heard(.feel(.right)))
        XCTAssertEqual(burst.after, want.burstAt); XCTAssertEqual(tint.page, 0)
        tint.due(burst); XCTAssertEqual(tint.page, 1)
        XCTAssertNil(tint.heard(.feel(.drop))); XCTAssertNil(tint.page, "缩回句号就换回主题")
    }

    func testAnOldTimerDoesNotRepaint() throws {
        var tint = QZShellTint()
        XCTAssertNil(tint.opened(skips: true)); XCTAssertEqual(tint.page, 0, "减弱动态：马上就是")
        // 减弱动态胀破只有 0.1 秒，0.3 秒那次到点时已经换回来了
        let burst = try XCTUnwrap(tint.heard(.feel(.right)))
        _ = tint.heard(.feel(.drop)); tint.due(burst); XCTAssertNil(tint.page)
        _ = tint.opened(skips: true); _ = tint.heard(.settled); XCTAssertNil(tint.page)
    }

    /// 真的让句号演一遍，看它报的动静换不换得对。
    func testTheRealDotDrivesThePages() {
        for look in [Look.stardust, .survival] {
            for reduced in [false, true] {
                var (desk, _) = dot(look, reduced: reduced), tint = QZShellTint(), pages: [Int?] = [], due: [(at: Double, what: QZShellTint.Later)] = [], now = 0.0
                func take(_ later: QZShellTint.Later?) { if let later { due.append((now + later.after, later)) } }
                take(tint.opened(skips: reduced)); pages.append(tint.page)
                func run(_ seconds: Double) {
                    for _ in 0..<Int(seconds * 60) {
                        now += 1.0 / 60
                        for event in desk.tick(1.0 / 60) { take(tint.heard(event)) }
                        for item in due where item.at <= now { tint.due(item.what) }
                        due.removeAll { $0.at <= now }
                        if pages.last! != tint.page { pages.append(tint.page) }
                    }
                }
                run(2.5)
                for event in desk.choose(1, phase: .playing) { take(tint.heard(event)) }
                _ = desk.sync(phase: .sending, refusals: 0); run(1.5)
                _ = desk.sync(phase: .right(QZVerdict(.right)), refusals: 0); run(5)
                XCTAssertEqual(pages, reduced ? [0, nil] : [nil, 0, 1, nil], "\(look) \(reduced)")
            }
        }
    }

    func testStatusBarFlipsLikeThePrototype() throws {
        for bar in try cases().bars {
            var skin = Skin.of(.stardust, .standard); skin.isLight = bar.light
            let ground = RGBA(bar.ground)
            XCTAssertEqual(QZBarColors(ground: ground, ink: ground).flipsStatusBar(skin), bar.flip, String(bar.ground, radix: 16) + " \(bar.light)")
        }
    }

    // MARK: 上面那一行

    func testTopRowClearsTheTitle() throws {
        let want = try cases()
        XCTAssertEqual([QZShellLayout().hintX, QZShellLayout().hintY], [want.hint[0], want.hint[1]])
        for (width, height, top) in [(375.0, 667.0, 20.0), (390, 844, 47), (393, 852, 59), (402, 874, 62), (440, 956, 62)] {
            let layout = QZShellLayout(width: width, height: height, safeTop: top, safeBottom: 34)
            let context = QZContext(look: .stardust, width: width, top: layout.questionTop, bottom: layout.bodyBottom)
            let title = QZChoiceDotLayout(title: "灯", options: ["左", "右"], context: context, measure: measure).top
            if top == 47 { XCTAssertEqual(title, want.titleTop) }
            XCTAssertLessThanOrEqual(layout.coverRetryY + QZShellLayout.messageHeight, layout.coverLineY)
            XCTAssertLessThanOrEqual(layout.coverLineY + 2, title)
        }
    }

    // MARK: 找回来的那一项

    private func reopened(_ index: Int = 1) throws -> QZShell {
        let question = QZSamples.short(.choice)
        let saved = QZSavedRequest(.init(id: "a", questionID: question.id, payload: .pick(index: index, optionID: "o\(index + 1)")), scope: "局1", stepID: nil)
        let shell = QZShell(question: question, scope: "局1", saved: saved)
        XCTAssertTrue(shell.isRestored)
        return shell
    }

    func testLastPickLivesUntilTheNextAnswer() throws {
        var s = try reopened()
        XCTAssertEqual(s.lastPick, 1); XCTAssertEqual(s.phase, .unsent)
        _ = s.resend(); XCTAssertEqual(s.lastPick, 1)
        _ = s.receive(.verdict(.init(.wrong, reply: "不在。")), for: "a", now: 1)
        XCTAssertEqual(s.lastPick, 1, "刚判错，画面还要用它"); XCTAssertEqual(s.session.misses, 1)
        _ = s.handle(.submit(.pick(index: 0, optionID: "o1")), now: 2, id: "b"); XCTAssertNil(s.lastPick)

        var refused = try reopened()
        _ = refused.resend(); _ = refused.receive(.refused(retryAt: 0), for: "a", now: 1); XCTAssertNil(refused.lastPick); XCTAssertEqual(refused.refusals, 1)
        XCTAssertNil(QZShell(question: QZSamples.short(.choice), scope: "局1").lastPick)
    }

    private func dot(_ look: Look, reduced: Bool = false) -> (QZChoiceDotDesk, [String]) {
        let texts = ["守门人", "送信的孩子", "住在楼上的画家"]
        let context = QZContext(look: look, reduced: reduced, top: 122, bottom: 804)
        let layout = QZChoiceDotLayout(title: "灯是谁关的？", options: texts, context: context, measure: measure)
        return (QZChoiceDotDesk(options: texts.enumerated().map { QZItem(id: "o\($0.offset + 1)", text: $0.element) }, layout: layout, context: context), texts)
    }

    func testTheDotComesBackSwollenAndBreaksInPlace() {
        for look in [Look.stardust, .survival] {
            for reduced in [false, true] {
                var (desk, _) = dot(look, reduced: reduced)
                XCTAssertFalse(desk.pickUp(1, phase: .unsent, refusals: 0).contains(.submit(.pick(index: 1, optionID: "o2"))), "不再交一遍")
                XCTAssertEqual(desk.pending, 1); XCTAssertTrue(desk.isUnsent); XCTAssertGreaterThan(desk.ring.circles[1].swell, 0.5)
                for _ in 0..<120 { _ = desk.tick(1.0 / 60) }
                XCTAssertEqual(desk.pending, 1, "一直等着"); XCTAssertTrue(desk.isUnsent)
                _ = desk.sync(phase: .sending, refusals: 0); XCTAssertFalse(desk.isUnsent)
                let wrong = QZVerdict(.wrong, reply: "他那天不在。")
                var events = desk.sync(phase: .wrong(wrong), refusals: 0)
                for _ in 0..<150 { events += desk.tick(1.0 / 60) }
                XCTAssertEqual(desk.misses, [.init(index: 1, reply: "他那天不在。")]); XCTAssertEqual(desk.ring.alive, [0, 2])
                XCTAssertEqual(events.filter { $0 == .feel(.wrong) }.count, 1); XCTAssertEqual(desk.ring.stage, .play)
            }
        }
    }

    func testTheDotOpenedAfterTheVerdictBreaksTheSameOne() {
        var (desk, _) = dot(.stardust)
        _ = desk.pickUp(2, phase: .wrong(QZVerdict(.wrong, reply: "不是。")), refusals: 0)
        for _ in 0..<150 { _ = desk.tick(1.0 / 60) }
        XCTAssertEqual(desk.misses.map(\.index), [2])
        // 已经动过手了，或者编号对不上：当没有
        for (index, phase) in [(1, QZSession.Phase.playing), (9, .unsent)] {
            var (plain, _) = dot(.stardust)
            _ = plain.pickUp(index, phase: phase, refusals: 0); XCTAssertNil(plain.pending); XCTAssertTrue(plain.misses.isEmpty)
        }
    }

    func testARightReceiptAfterReopeningStillPlaysOut() {
        var (desk, _) = dot(.survival)
        _ = desk.pickUp(0, phase: .sending, refusals: 0)
        var events = desk.sync(phase: .right(QZVerdict(.right)), refusals: 0)
        for _ in 0..<300 { events += desk.tick(1.0 / 60) }
        XCTAssertEqual(events.filter { $0 == .settled }.count, 1)
    }

    func testTheBambooComesBackPressedAndBreaksInPlace() {
        let texts = ["守门人", "送信的孩子", "住在楼上的画家"]
        for look in [Look.paper, .cyber] {
            for reduced in [false, true] {
                let layout = QZChoiceBambooLayout(texts: texts, context: QZContext(look: look), measure: slatMeasure)
                var stack = QZChoiceBambooStack(layout: layout, look: look, reduced: reduced)
                XCTAssertTrue(stack.pickUp(1, phase: .unsent)); XCTAssertEqual(stack.stage, .hold); XCTAssertEqual(stack.standing, 1)
                XCTAssertTrue(stack.takeCues().isEmpty, "不再交一遍")
                stack.receive(QZVerdict(.wrong, reply: "他那天不在。"))
                for _ in 0..<240 { stack.step(1.0 / 60) }
                XCTAssertEqual(stack.stage, .free); XCTAssertTrue(stack.slats[1].isBroken); XCTAssertEqual(stack.slats[1].reply, "他那天不在。")
                XCTAssertFalse(stack.slats[0].isBroken)

                var late = QZChoiceBambooStack(layout: layout, look: look, reduced: reduced)
                XCTAssertTrue(late.pickUp(2, phase: .wrong(QZVerdict(.wrong, reply: "不是。"))))
                for _ in 0..<240 { late.step(1.0 / 60) }
                XCTAssertTrue(late.slats[2].isBroken)

                var plain = QZChoiceBambooStack(layout: layout, look: look, reduced: reduced)
                XCTAssertFalse(plain.pickUp(1, phase: .playing)); XCTAssertFalse(plain.pickUp(9, phase: .unsent)); XCTAssertNil(plain.chosen)
            }
        }
    }

    // MARK: 走到头没有回应

    func testStoryWithoutAReplyShowsTheLastParagraph() {
        // 画面还在、又没有回应的，由画面接着写（testTheEndingIsSaidExactlyOnce）；这里看外壳自己写的那几种
        func end(_ verdict: QZVerdict) -> QZShell {
            var s = QZShell(question: QZSamples.short(.story), scope: "局1"); s.entered()
            _ = s.handle(.submit(.branch(index: 0, optionID: "o1")), now: 0, id: "a")
            _ = s.receive(.verdict(verdict), for: "a", now: 1); _ = s.handle(.settled, now: 2, id: "")
            XCTAssertEqual(s.stage, .reading)
            return s
        }
        let last = QZStoryStep(id: "s9", text: "灯又亮了。", options: [], terminal: true)
        XCTAssertEqual(end(QZVerdict(.next(last))).closing, "")
        XCTAssertEqual(end(QZVerdict(.next(last), reply: " \n")).closing, "", "只有空白也算空")
        XCTAssertEqual(end(QZVerdict(.next(last), reply: "楼下没有人。")).closing, "楼下没有人。")
        if case let .story(step) = QZSamples.short(.story).body { XCTAssertEqual(end(QZVerdict(.ended)).closing, step.text) }
        // 别的题没有回应就是没有
        XCTAssertEqual(QZShell(question: QZSamples.short(.order), scope: "局1", passed: QZVerdict(.right)).closing, "")
    }

    // MARK: 收不收得下

    func testCanStart() {
        for look in Look.allCases {
            for kind in QZKind.allCases {
                XCTAssertTrue(QZShell.canStart(QZSamples.short(kind), look: look), "\(kind) \(look)"); XCTAssertTrue(QZShell.canStart(QZSamples.longest(kind), look: look), "\(kind) \(look) 最长")
            }
            func no(_ body: QZBody, _ why: String) { XCTAssertFalse(QZShell.canStart(QZQuestion(id: "q", title: "题", body: body), look: look), why) }
            func items(_ n: Int) -> [QZItem] { (0..<n).map { QZItem(id: "i\($0)", text: "字") } }
            no(.choice([]), "没有选项"); no(.choice(items(7)), "七项画不下"); no(.choice([QZItem(id: "a", text: "一"), QZItem(id: "a", text: "二")]), "编号重了"); no(.choice([QZItem(id: "a", text: "")]), "空字")
            no(.image([]), "没有图"); no(.order(items(1), word: nil), "一条没法排"); no(.order(items(9), word: nil), "太多")
            no(.spell(slots: [QZSlot(index: 0, kind: .prefilled, char: "字")], pool: ["甲"]), "没有空格"); no(.spell(slots: [QZSlot(index: 0, kind: .blank)], pool: []), "没有字")
            no(.match(left: items(3), right: items(2)), "右边不够"); no(.sorting(bins: items(1), items: items(2)), "一类没法分")
            no(.story(QZStoryStep(id: "s", text: "完", options: [], terminal: true)), "已经到头")
        }
    }
}
