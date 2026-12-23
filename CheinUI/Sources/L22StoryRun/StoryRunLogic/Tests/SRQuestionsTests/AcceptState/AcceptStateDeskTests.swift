import SRCore
import XCTest
@testable import SRQuestions

/// 八种画面各走一遍：选、撤、交、等、对、错、再来、没送到重交、来晚、连点、冷却、没收、剧情多段。
/// 外壳是真的 `QZShell`，题是真的 Desk 或 Board，服务器是假的。
final class AcceptStateDeskTests: XCTestCase {
    static let all: [(String, QZKind, Look, (QZQuestion, QZContext) -> any AcceptRig)] = [
        ("竹简", .choice, .paper, { AcceptBambooRig($0, $1) }), ("句号", .choice, .stardust, { AcceptDotRig($0, $1) }), ("选图", .image, .paper, { AcceptImageRig($0, $1) }),
        ("选字", .spell, .paper, { AcceptSpellRig($0, $1) }), ("排序", .order, .paper, { AcceptOrderRig($0, $1) }), ("连线", .match, .survival, { AcceptMatchRig($0, $1) }),
        ("分类", .sorting, .paper, { AcceptSortingRig($0, $1) }), ("剧情", .story, .paper, { AcceptStoryRig($0, $1) }),
    ]
    static func hosts(judged: Bool = false) -> [AcceptHost] {
        all.filter { !judged || $0.1 != .story }.map { name, kind, look, make in
            AcceptHost(name, QZSamples.short(kind), QZContext(look: look, top: kind == .choice && look == .stardust ? 122 : 150, bottom: 800), make)
        }
    }

    func testChangingYourMindSendsNothing() {
        for var h in Self.hosts() {
            h.wait(12) { $0.rig.canAct }; XCTAssertTrue(h.rig.canAct, h.name + "：一直不能动")
            h.take(h.rig.undo(h.shell.phase)); h.wait(1.5)
            XCTAssertTrue(h.asks.isEmpty, h.name + "：反悔了还是交了"); XCTAssertEqual(h.shell.phase, .playing, h.name); XCTAssertFalse(h.rig.isWaiting, h.name)
            h.act(right: true); XCTAssertEqual(h.asks.count, 1, h.name + "：反悔以后交不出去")
        }
    }
    func testOneAnswerIsSentOnceHoweverLongItWaits() {
        for var h in Self.hosts() {
            h.act(right: false); XCTAssertEqual(h.asks.count, 1, h.name); XCTAssertEqual(h.shell.phase, .sending, h.name); XCTAssertTrue(h.rig.isWaiting, h.name)
            if let r = h.asks.first { XCTAssertTrue(QZSession.fits(r.payload, h.shell.question.body), h.name) }
            for _ in 0..<5 { h.take(h.rig.act(right: true, h.shell.phase)); h.wait(0.1) }
            h.wait(5); XCTAssertEqual(h.asks.count, 1, h.name + "：连点或者等久了又交了一份"); XCTAssertTrue(h.rig.isWaiting, h.name + "：没等到回执就不等了")
            XCTAssertEqual(h.times(.settled) + h.times(.feel(.right)) + h.times(.feel(.wrong)), 0, h.name + "：回执没到就演了对错")
        }
    }
    func testWrongThenAgainThenRight() {
        for var h in Self.hosts(judged: true) {
            h.act(right: false); h.judge(); h.wait(6)
            XCTAssertEqual(h.times(.feel(.wrong)), 1, h.name + "：错了没演"); XCTAssertEqual(h.times(.settled) + h.times(.feel(.right)), 0, h.name); XCTAssertEqual(h.shell.session.misses, 1, h.name)
            h.act(right: true); XCTAssertEqual(h.asks.count, 2, h.name + "：错了以后交不出第二份"); XCTAssertEqual(h.times(.touched), 1, h.name + "：再动手没报 touched，或者报了几次")
            h.judge(); h.finish()
            XCTAssertEqual(h.times(.settled), 1, h.name + "：收尾没报，或者报了两次"); XCTAssertTrue(h.shell.canContinue, h.name + "：不能继续"); XCTAssertFalse(h.effects.contains(.star), h.name + "：错过还给星")
        }
    }
    func testRightTheFirstTime() {
        for var h in Self.hosts() {
            h.finish()
            XCTAssertEqual(h.times(.settled), 1, h.name); XCTAssertEqual(h.times(.feel(.wrong)), 0, h.name); XCTAssertTrue(h.shell.canContinue, h.name)
            XCTAssertEqual(h.effects.contains(.star), h.shell.question.body.kind != .story, h.name + "：一次答对一颗星，剧情没有")
            let n = h.asks.count; h.take(h.rig.act(right: true, h.shell.phase)); h.wait(2); XCTAssertEqual(h.asks.count, n, h.name + "：做完了还能交")
        }
    }
    func testOfflineKeepsTheAnswerAndResendsTheSameOne() {
        for var h in Self.hosts() {
            h.act(right: true); guard let first = h.asks.first else { XCTFail(h.name); continue }
            h.answer(.offline); XCTAssertEqual(h.shell.phase, .unsent, h.name); h.wait(6)
            XCTAssertTrue(h.rig.isWaiting, h.name + "：没送到，摆好的却放开了"); h.take(h.rig.act(right: false, h.shell.phase)); XCTAssertEqual(h.asks.count, 1, h.name)
            h.run(h.shell.resend()); h.run(h.shell.resend()); h.update(); XCTAssertEqual(h.asks, [first, first], h.name + "：重交的不是同一份，或者连点发了两次")
            h.judge(); h.finish(); XCTAssertEqual(h.times(.settled), 1, h.name); XCTAssertTrue(h.shell.session.firstTry, h.name + "：断网算成了答错")
        }
    }
    func testLateAndRepeatedReceipts() {
        for var h in Self.hosts() {
            h.act(right: true); h.answer(.offline); h.wait(1); h.answer(.verdict(QZVerdict(.right)), for: "别的一次"); XCTAssertEqual(h.shell.phase, .unsent, h.name)
            h.judge(); let was = h.shell; guard let id = h.asks.first?.id else { XCTFail(h.name); continue }
            h.answer(.verdict(QZVerdict(.wrong)), for: id); h.answer(.offline, for: id); XCTAssertEqual(h.shell, was, h.name + "：旧回执又改了一次")
            h.finish(); XCTAssertEqual(h.times(.settled), 1, h.name); XCTAssertEqual(h.shell.session.misses, 0, h.name)
        }
    }
    func testRefusedLetsGoAndIsNotAMiss() {
        for var h in Self.hosts() {
            h.act(right: true); h.answer(.refused(retryAt: h.now + 1)); XCTAssertEqual(h.shell.phase, .playing, h.name); h.wait(2)
            XCTAssertFalse(h.rig.isWaiting, h.name + "：没收了还绷着"); XCTAssertEqual(h.times(.feel(.wrong)), 0, h.name + "：没收演成了答错"); XCTAssertEqual(h.shell.session.misses, 0, h.name)
            h.act(right: true); XCTAssertEqual(h.asks.count, 2, h.name + "：没收以后交不出去"); h.judge(); h.finish(); XCTAssertTrue(h.shell.canContinue, h.name)
        }
    }
    func testCoolingDown() {
        for var h in Self.hosts(judged: true) {
            h.act(right: false); h.judge(cooldown: 30); h.act(right: true)
            XCTAssertEqual(h.asks.count, 1, h.name + "：冷却里交出去了"); XCTAssertEqual(h.shell.refusals, 1, h.name); h.wait(1.5); XCTAssertFalse(h.rig.isWaiting, h.name + "：冷却里交了一次，就一直绷着")
            h.wait(max(0, h.shell.session.readyAt - h.now) + 0.1); h.act(right: true); XCTAssertEqual(h.asks.count, 2, h.name + "：冷却完了交不出去"); XCTAssertEqual(h.shell.session.misses, 1, h.name)
        }
    }
    func testReducedMotionWalksTheSameSteps() {
        for (name, kind, look, make) in Self.all {
            var h = AcceptHost(name, QZSamples.short(kind), QZContext(look: look, reduced: true, top: 150, bottom: 800), make)
            if kind != .story { h.act(right: false); h.judge(); h.wait(3); XCTAssertEqual(h.times(.feel(.wrong)), 1, name) }
            h.finish(); XCTAssertEqual(h.times(.settled), 1, name); XCTAssertTrue(h.shell.canContinue, name)
        }
    }
    func testStoryGoesPageByPage() {
        var h = AcceptHost("剧情", QZSamples.short(.story), QZContext(look: .paper)) { AcceptStoryRig($0, $1) }
        func page(_ n: Int, end: Bool = false) -> QZStoryStep { QZStoryStep(id: "s\(n)", text: "第 \(n) 段，灯又暗了一点。", options: end ? [] : [QZItem(id: "x\(n)", text: "把门关上"), QZItem(id: "y\(n)", text: "再等一等")], terminal: end) }
        h.act(right: false); h.answer(.verdict(QZVerdict(.next(page(2))))); XCTAssertEqual(h.shell.phase, .playing); XCTAssertEqual(h.times(.settled), 0)
        h.act(right: true); XCTAssertEqual(h.asks.map(\.payload), [.branch(index: 0, optionID: "o1"), .branch(index: 1, optionID: "y2")], "第二段交的是第二段的选项")
        h.answer(.offline); h.run(h.shell.resend()); h.update(); XCTAssertEqual(h.asks.count, 3); h.answer(.verdict(QZVerdict(.next(page(3)))))
        h.act(right: false); h.answer(.verdict(QZVerdict(.next(page(4, end: true)), reply: "天亮了。"))); h.wait(14) { $0.shell.stage == .reading }
        XCTAssertEqual(h.times(.settled), 1); XCTAssertTrue(h.shell.canContinue); XCTAssertEqual(h.shell.path.map(\.option.id), ["o1", "y2", "x3"]); XCTAssertEqual(h.shell.path.map(\.stepID), ["s1", "s2", "s3"])
    }
}
