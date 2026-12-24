import XCTest
import SRCore
@testable import SRStory

private func text(_ id: String, _ s: String) -> StoryBlock { StoryBlock(id: id, kind: .text(s)) }
private func stop(_ id: Int, _ state: StoryStop.State) -> StoryBlock { StoryBlock(id: "s\(id)", kind: .stop(StoryStop(id: id, name: "旧物柜台", state: state))) }

private let none = StoryRunSnapshot(vitals: nil)

final class PageFlowTests: XCTestCase {
    func testOrderAndNothingLost() {
        let blocks = [text("a", "柜台上有一只旧收音机。"), StoryBlock(id: "i", kind: .image(nil, alt: "收音机", aspect: 4 / 3)), stop(1, .done(.none)),
                      text("b", "它还响着。"), StoryBlock(id: "d", kind: .rollEntry(label: "陪我掷一次")),
                      StoryBlock(id: "x", kind: .side(StorySide(id: "x", name: "没寄出的明信片", lines: [])))]
        let rows = StoryPageFlow.rows(blocks)
        XCTAssertEqual(rows.map(\.id), ["a", "i", "s1", "b", "x"])
        XCTAssertEqual(rows.flatMap { [$0.id] + $0.tails.map(\.id) }, blocks.map(\.id))
        XCTAssertEqual(StoryPageFlow.rowID(of: "d", in: rows), "b")
    }
    /// 题的收尾说过的那句，故事里不出第二遍；没说过的、别的站的、没开掷骰的（`heard` 是空的）一行都不变。
    func testALineTheQuestionSaidIsNotToldAgain() {
        let blocks = [stop(1, .done(.text("收音机"))), text("story", "柜台上有一只旧收音机。"), text("passed", "它还响着。 \n没人关。"), StoryBlock(id: "d", kind: .rollEntry(label: "陪我掷一次")),
                      stop(2, .done(.none)), text("p2", "它还响着。\n没人关。"), stop(3, .open), text("p3", "灯灭了。")]
        let said = "它还响着。\n没人关。", all = StoryPageFlow.rows(blocks)
        XCTAssertEqual(StoryPageFlow.rows(blocks, heard: [:]), all)
        let rows = StoryPageFlow.rows(blocks, heard: [1: said])
        XCTAssertEqual(rows.map(\.id), ["s1", "story", "s2", "p2/0", "p2", "s3", "p3"])
        XCTAssertEqual(StoryPageFlow.rowID(of: "d", in: rows), "story", "骰子还在，跟到前一句后面")
        XCTAssertEqual(StoryPageFlow.rows(blocks, heard: [1: "", 2: "别的话"]), all)
        XCTAssertEqual(StoryPageFlow.rows(blocks, heard: [3: "灯灭了。"]), all, "还没做完的站不管")
        XCTAssertEqual(StoryPageFlow.rows([stop(1, .done(.none)), text("a", "它还响着。"), text("b", "它还响着。")], heard: [1: "它还响着。"]).map(\.id), ["s1", "b"])
    }
    func testDieWithoutSentenceKeepsItsOwnRow() {
        let rows = StoryPageFlow.rows([StoryBlock(id: "d", kind: .rollEntry(label: "掷"))])
        XCTAssertEqual(rows.map(\.id), ["d"]); XCTAssertEqual(rows[0].tails.count, 1)
    }
    /// 一个换行一段；骰子跟最后一段；块的 id 还找得到。
    func testEachLineIsItsOwnParagraph() {
        let rows = StoryPageFlow.rows([StoryBlock(id: "t", kind: .text("一\n\n 二 \n三")), StoryBlock(id: "d", kind: .rollEntry(label: "掷")), StoryBlock(id: "空", kind: .text(" \n"))])
        XCTAssertEqual(rows.map(\.id), ["t/0", "t/1", "t"])
        XCTAssertEqual(rows.map(\.kind), [.text("一"), .text("二"), .text("三")])
        XCTAssertEqual(rows.map(\.tails.count), [0, 0, 1])
        XCTAssertEqual(StoryPageFlow.rowID(of: "d", in: rows), "t")
    }

    func testPendingStop() {
        XCTAssertNil(StoryPageFlow.pendingStop([text("a", "一"), stop(1, .done(.none))], in: none))
        for state in [StoryStop.State.locked("先去柜台"), .open, .arrived, .checking] {
            XCTAssertEqual(StoryPageFlow.pendingStop([stop(1, .done(.none)), stop(2, state)], in: none)?.id, 2)
        }
        XCTAssertNil(StoryPageFlow.pendingStop([StoryBlock(id: "x", kind: .side(StorySide(id: "x", name: "支线", lines: [])))], in: none), "支线不挡主线")
    }
    /// 有分支时听服务器的 road：到不了的那一站不挡路，走到终点站就都不挡。
    func testUnreachableStopNeverBlocks() {
        let blocks = [stop(1, .done(.none)), stop(2, .locked("先去柜台")), stop(3, .done(.none))]
        var run = StorySample.snapshot()
        run.road = RunState.Road(now: 4, over: false); XCTAssertNil(StoryPageFlow.pendingStop(blocks, in: run))
        run.road = RunState.Road(now: 0, over: true); XCTAssertNil(StoryPageFlow.pendingStop(blocks, in: run))
        run.road = RunState.Road(now: 2, over: false); XCTAssertEqual(StoryPageFlow.pendingStop(blocks, in: run)?.id, 2)
    }
    /// 路上那颗没掷：下一章照进，结尾要先回去掷。
    func testUnrolledDieHoldsOnlyTheEnding() {
        let done = [stop(1, .done(.none))]
        var run = StorySample.snapshot(); run.rollable = .mid
        XCTAssertNil(StoryPageFlow.hold(done, in: run, last: false)); XCTAssertEqual(StoryPageFlow.hold(done, in: run, last: true), .die)
        run.rollable = .end; XCTAssertNil(StoryPageFlow.hold(done, in: run, last: true), "骰子那站被分支绕过，直接掷结尾")
        XCTAssertNil(StoryPageFlow.hold(done, in: none, last: true), "没有掷骰")
        XCTAssertEqual(StoryPageFlow.hold([stop(2, .open)], in: run, last: true)?.id, 2)
    }
    func testVisibleOnlyInTheClearPart() {
        let l = StoryPageLayout(width: 393, height: 852, safeTop: 59, safeBottom: 34)
        XCTAssertTrue(l.visible(top: 400, height: 40, offset: 0))
        XCTAssertFalse(l.visible(top: 100, height: l.fadeTop - 100, offset: 0), "还压在顶栏下面"); XCTAssertFalse(l.visible(top: 852 - l.fadeBottom, height: 40, offset: 0))
        XCTAssertTrue(l.visible(top: -500, height: 3000, offset: 0), "比一屏还高")
    }
    func testGrowth() {
        let g = StoryPageFlow.growth(old: ["a"], new: ["a", "b", "c"])
        XCTAssertNil(g["a"]); XCTAssertEqual(g["b"]!, 0.25, accuracy: 1e-9); XCTAssertEqual(g["c"]!, 0.51, accuracy: 1e-9)
    }
    func testChapterNumbers() { XCTAssertEqual([1, 10, 12, 20, 34, 100].map(StoryPageNumber.zh), ["一", "十", "十二", "二十", "三十四", "100"]) }
}

final class PagePlaceTests: XCTestCase {
    private let line = 150.0
    private func frames(_ heights: [(String, Double)], from: Double = 300, length: Int? = 40) -> [StoryRowFrame] {
        var y = from
        return heights.map { id, h in defer { y += h + 26 }; return StoryRowFrame(id: id, top: y, height: h, length: length) }
    }
    func testBiggerTypeComesBackToTheSameSentence() {
        let small = frames([("a", 100), ("b", 200), ("c", 100)]), big = frames([("a", 310), ("b", 620), ("c", 310)])
        let y = small[1].top + 100 - line
        let place = StoryPlaceMath.capture(chapterID: "1", frames: small, offset: y, line: line)
        XCTAssertEqual(place.blockID, "b"); XCTAssertEqual(place.fraction, 0.5, accuracy: 1e-9)
        let back = StoryPlaceMath.offset(for: place, chapterID: "1", frames: big, line: line, maxOffset: 9999)
        XCTAssertEqual(back + line, big[1].top + 310, accuracy: 1e-9)
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: small, line: line, maxOffset: 9999), y, accuracy: 1e-9)
    }
    func testBlockGrewOrSomethingWasInsertedAbove() {
        let old = frames([("a", 100), ("b", 200)])
        let place = StoryPlaceMath.capture(chapterID: "1", frames: old, offset: old[1].top + 100 - line, line: line)
        let new = [StoryRowFrame(id: "n", top: 300, height: 500, length: 90), StoryRowFrame(id: "b", top: 900, height: 400, length: 80)]
        // 原来 40 字读到一半是第 20 字；现在 80 字，第 20 字在四分之一处。
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: new, line: line, maxOffset: 9999) + line, 1000, accuracy: 1e-9)
    }
    func testRemovedBlockFallsBackToTheNearestOneBefore() {
        let old = frames([("a", 100), ("b", 100), ("c", 100), ("d", 100)])
        let place = StoryPlaceMath.capture(chapterID: "1", frames: old, offset: old[2].top + 30 - line, line: line)
        XCTAssertEqual(place.before, ["b", "a"])
        let new = frames([("a", 100), ("d", 100)])
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: new, line: line, maxOffset: 9999) + line, new[0].top + 100)
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: frames([("z", 100)]), line: line, maxOffset: 9999), 0)
    }
    func testTopOtherChapterAndClamping() {
        let f = frames([("a", 100)])
        XCTAssertEqual(StoryPlaceMath.capture(chapterID: "1", frames: f, offset: 0, line: 400), .top("1"))
        let place = StoryReadingPlace(chapterID: "1", blockID: "a", fraction: .nan)
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "2", frames: f, line: line, maxOffset: 9999), 0)
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: f, line: line, maxOffset: 9999), 150)
        XCTAssertEqual(StoryPlaceMath.offset(for: place, chapterID: "1", frames: f, line: line, maxOffset: 40), 40)
    }
    func testRelayoutScrollIsNotReading() {
        let small = frames([("a", 100), ("b", 200)]), big = frames([("a", 300), ("b", 600)])
        var k = StoryPlaceKeeper(chapterID: "1", saved: nil, layout: "small")
        XCTAssertFalse(k.scrolled(frames: small, offset: 200, line: line, layout: "small"), "还没回到原位，不能记")
        XCTAssertNil(k.settled(frames: [small[0]], rows: 2, line: line, maxOffset: 9999), "没量齐")
        XCTAssertEqual(k.settled(frames: small, rows: 2, line: line, maxOffset: 9999), 0); k.restored()
        XCTAssertTrue(k.scrolled(frames: small, offset: small[1].top + 50 - line, line: line, layout: "small"))
        let was = k.place
        XCTAssertFalse(k.scrolled(frames: big, offset: 0, line: line, layout: "big"))
        XCTAssertEqual(k.place, was)
        XCTAssertEqual(k.settled(frames: big, rows: 2, line: line, maxOffset: 9999)! + line, big[1].top + 150)
    }
    /// 没点「出发」就退出：分法按账号和这一局留着，和读到哪分开存。
    func testSplitIsKept() throws {
        let name = "split.\(UUID().uuidString)", d = try XCTUnwrap(UserDefaults(suiteName: name)); defer { d.removePersistentDomain(forName: name) }
        let a = try XCTUnwrap(StoryPlaceScope(account: "甲", run: "1")), b = try XCTUnwrap(StoryPlaceScope(account: "甲", run: "2")), split = RunStats(hp: 5, sta: 8, luck: 1)
        XCTAssertNil(StorySplitDefaults(d).load(a))
        StorySplitDefaults(d).save(split, a)
        XCTAssertEqual(StorySplitDefaults(d).load(a), split); XCTAssertNil(StorySplitDefaults(d).load(b)); XCTAssertNil(StoryPlaceDefaults(d).load(a), "不能当成开场看过了")
        StorySplitDefaults(d).remove(a); XCTAssertNil(StorySplitDefaults(d).load(a))
    }

    func testAccountsAndRunsStaySeparateAndSurviveRestart() throws {
        let suite = "story-page-\(UUID().uuidString)", d = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { d.removePersistentDomain(forName: suite) }
        let a = try XCTUnwrap(StoryPlaceScope(account: "甲", run: "1")), b = try XCTUnwrap(StoryPlaceScope(account: "乙", run: "1")), a2 = try XCTUnwrap(StoryPlaceScope(account: "甲", run: "2"))
        let place = StoryReadingPlace(chapterID: "1", blockID: "b", fraction: 0.4, length: 9, before: ["a"])
        StoryPlaceDefaults(d).save(place, a)
        XCTAssertEqual(StoryPlaceDefaults(d).load(a), place)
        XCTAssertNil(StoryPlaceDefaults(d).load(b)); XCTAssertNil(StoryPlaceDefaults(d).load(a2))
        XCTAssertNotEqual(StoryPlaceScope(account: "a.b", run: "c")!.key, StoryPlaceScope(account: "a", run: "b.c")!.key)
        XCTAssertNil(StoryPlaceScope(account: nil, run: "1")); XCTAssertNil(StoryPlaceScope(account: "甲", run: ""))
        d.set(Data("坏的".utf8), forKey: b.key); XCTAssertNil(StoryPlaceDefaults(d).load(b))
        StoryPlaceDefaults(d).remove(a); XCTAssertNil(StoryPlaceDefaults(d).load(a))
    }
}

final class PageWayTests: XCTestCase {
    /// 从头滑到底：手指滑一下，惯性滑完。返回到底的时刻。
    @discardableResult private func swipe(_ w: inout StoryPageWay, at t: Double, to p: Double = 1, coast: Double = 0.4) -> Double {
        let base = t * 10_000
        w.scrolled(offset: base, progress: 0, atBottom: false, touch: .finger, at: t)
        w.scrolled(offset: base + 300, progress: p / 2, atBottom: false, touch: .finger, at: t + 0.1)
        w.scrolled(offset: base + 600, progress: p, atBottom: p >= 1, touch: .coast, at: t + 0.1 + coast)
        return t + 0.1 + coast
    }
    func testSettlesThenEntersOnce() {
        var w = StoryPageWay(openedAt: 0, pending: nil)
        let t = swipe(&w, at: 1)
        XCTAssertTrue(w.waiting)
        XCTAssertNil(w.tick(touch: .none, auto: true, at: t + 0.1), "还没停稳")
        XCTAssertNil(w.tick(touch: .finger, auto: true, at: t + 0.3), "手指还按着")
        XCTAssertEqual(w.tick(touch: .none, auto: true, at: t + 0.5), .enter)
        XCTAssertNil(w.tick(touch: .none, auto: true, at: t + 0.7)); XCTAssertNil(w.tap(at: t + 0.8))
    }
    func testNotAtTheEndNeverEnters() {
        for p in [0.0, 0.5, 0.97] {
            var w = StoryPageWay(openedAt: 0, pending: nil); let t = swipe(&w, at: 1, to: p)
            XCTAssertFalse(w.waiting); XCTAssertNil(w.tick(touch: .none, auto: true, at: t + 1))
        }
    }
    func testScrollingWithoutAHandOrWithVoiceOverDoesNotEnter() {
        var w = StoryPageWay(openedAt: 0, pending: nil)
        w.scrolled(offset: 0, progress: 0, atBottom: false, touch: .none, at: 1)
        w.scrolled(offset: 900, progress: 1, atBottom: true, touch: .none, at: 1.2)
        XCTAssertNil(w.tick(touch: .none, auto: true, at: 1.6))
        var v = StoryPageWay(openedAt: 0, pending: nil); let t = swipe(&v, at: 1)
        XCTAssertNil(v.tick(touch: .none, auto: false, at: t + 0.5)); XCTAssertEqual(v.tap(at: t + 0.6), .enter)
    }
    func testRestoredAtTheBottomStays() {
        var w = StoryPageWay(openedAt: 0, pending: nil)
        w.scrolled(offset: 900, progress: 1, atBottom: true, touch: .none, at: 0.1)
        w.scrolled(offset: 903, progress: 1, atBottom: true, touch: .finger, at: 5)
        XCTAssertFalse(w.waiting)
    }
    func testAStringOfFlicksEntersOneChapter() {
        var w = StoryPageWay(openedAt: 0, pending: nil), entered = 0, t = 1.0
        // 每 0.3 秒滑一下，手不停；主机每次都立刻换章，章都很短。
        for _ in 0..<30 {
            let end = swipe(&w, at: t, coast: 0.02)
            if w.tick(touch: .none, auto: true, at: end + 0.175) == .enter { entered += 1; w.open(at: end + 0.176, pending: nil) }
            t += 0.3
        }
        XCTAssertEqual(entered, 1)
        t += 1; let end = swipe(&w, at: t) // 停一下再滑，才是下一次
        XCTAssertEqual(w.tick(touch: .none, auto: true, at: end + 0.3), .enter)
    }
    func testUnfinishedStopBlocks() {
        var w = StoryPageWay(openedAt: 0, pending: 7)
        let t = swipe(&w, at: 1)
        XCTAssertEqual(w.tick(touch: .none, auto: true, at: t + 0.3), .blocked(7))
        XCTAssertNil(w.tick(touch: .none, auto: true, at: t + 0.5), "停在底下不反复提醒")
        XCTAssertEqual(w.tap(at: t + 1), .blocked(7)); XCTAssertFalse(w.left)
        w.setPending(nil); XCTAssertEqual(w.tap(at: t + 2), .enter)
    }
    func testHostFailedCanTryAgain() {
        var w = StoryPageWay(openedAt: 0, pending: nil)
        let t = swipe(&w, at: 1); XCTAssertEqual(w.tick(touch: .none, auto: true, at: t + 0.3), .enter)
        XCTAssertEqual(w.tap(at: t + 3), .enter)
        let u = swipe(&w, at: t + 10); XCTAssertEqual(w.tick(touch: .none, auto: true, at: u + 0.3), .enter)
    }
}

final class PageLayoutTests: XCTestCase {
    /// 宽、高、顶部安全区、底部安全区。
    private let phones = [(375.0, 667.0, 20.0, 0.0), (375, 812, 50, 34), (393, 852, 59, 34), (402, 874, 62, 34), (440, 956, 62, 34)]
    private let sizes = [1.0, 1.35, 1.6, 2.1, 3.12]

    /// 最大的一套正文字：纸本 18 号。
    private let words = StoryTextMetrics(look: .paper, pal: .standard)
    func testNumbersAtFourWidths() {
        XCTAssertEqual([375.0, 393, 402, 440].map { StoryPageLayout(width: $0, height: 852, safeTop: 59, safeBottom: 34).column }, [315, 333, 342, 380])
        XCTAssertEqual([375.0, 393, 402, 440].map { StoryPageLayout(width: $0, height: 852, safeTop: 59, safeBottom: 34, type: 3.12).column }, [335, 353, 362, 400])
        XCTAssertEqual(StoryPageLayout(width: 393, height: 852, safeTop: 59, safeBottom: 34).lead, 256)
        for p in phones { for s in sizes {
            let l = StoryPageLayout(width: p.0, height: p.1, safeTop: p.2, safeBottom: p.3, type: s)
            XCTAssertGreaterThan(l.lead, l.fadeTop, "标题不压顶栏")
            XCTAssertGreaterThan(l.height - l.fadeBottom, l.line)
            XCTAssertGreaterThanOrEqual(l.dieSlot, 44); XCTAssertGreaterThan(l.dieSlot, l.die)
            XCTAssertGreaterThan(l.column, l.dieSlot + words.size * s, "最后一个字和骰子放得进一行")
            XCTAssertGreaterThan(l.nextBottom, l.safeBottom + 44); XCTAssertLessThan(l.nextBottom, l.tail)
        } }
    }
    func testTapAreaNeverCoversTheSentence() {
        for s in sizes {
            let l = StoryPageLayout(width: 375, height: 812, safeTop: 50, safeBottom: 34, type: s)
            let h = StoryTailPlace.hit(slotX: 120, slotWidth: l.dieSlot, lineMidY: 60)
            XCTAssertGreaterThanOrEqual(h.x, 120); XCTAssertGreaterThanOrEqual(h.w, 44); XCTAssertGreaterThanOrEqual(h.h, 44)
            XCTAssertEqual(h.y + h.h / 2, 60)
        }
    }
    /// 估出一章的高度，按「一屏减去上下淡掉的部分」往下翻，每一行都要在看得清的地方出现过，最后下一章完全升起。
    func testAWholeChapterCanBeReadAtEverySize() {
        for p in phones { for s in sizes {
            let l = StoryPageLayout(width: p.0, height: p.1, safeTop: p.2, safeBottom: p.3, type: s)
            let em = words.size * s, lineH = words.lineHeight(scale: s), perLine = Int(l.column / em)
            XCTAssertGreaterThanOrEqual(perLine, 5)
            let clear = l.height - l.fadeBottom - l.fadeTop
            XCTAssertGreaterThan(clear, lineH * 2, "一屏至少看得清两行")
            let lines = 12 * ((60 + perLine - 1) / perLine)
            let textEnd = l.lead + 120 * s + Double(lines) * lineH + 12 * words.gap
            let maxOffset = textEnd + l.tail - l.height
            XCTAssertGreaterThan(maxOffset, 0)
            XCTAssertLessThanOrEqual(textEnd - maxOffset, l.height - l.fadeBottom, "最后一行能滑到看得清的地方")
            let rest = l.height - l.nextBottom - 64
            XCTAssertEqual(l.progress(nextTop: rest, rest: rest), 1); XCTAssertEqual(l.progress(nextTop: l.height, rest: rest), 0)
        } }
    }
    func testProgressIsMonotonic() {
        let l = StoryPageLayout(width: 393, height: 852, safeTop: 59, safeBottom: 34); var last = -1.0
        for y in stride(from: 900.0, through: 300, by: -10) { let p = l.progress(nextTop: y, rest: 392); XCTAssertGreaterThanOrEqual(p, last); last = p }
        XCTAssertEqual(last, 1); XCTAssertEqual(l.progress(nextTop: 850, rest: 850), 1)
    }
    func testNextLook() {
        XCTAssertEqual(StoryNextLook(progress: 1, isDie: false, reduced: false).opacity, 1)
        XCTAssertEqual(StoryNextLook(progress: 0, isDie: false, reduced: false).y, 46)
        XCTAssertEqual(StoryNextLook(progress: 0, isDie: true, reduced: false).turn, -480)
        for die in [true, false] { let r = StoryNextLook(progress: 0, isDie: die, reduced: true); XCTAssertEqual([r.x, r.y, r.turn], [0, 0, 0]) }
    }
    func testTitleCarry() {
        XCTAssertEqual(StoryCarry.start(from: 390, to: 256, height: 852, reduced: false), 134)
        XCTAssertEqual(StoryCarry.start(from: 390, to: 256, height: 852, reduced: true), 0)
        XCTAssertEqual(StoryCarry.start(from: nil, to: 256, height: 852, reduced: false), 0)
        XCTAssertEqual(StoryCarry.start(from: 2000, to: 256, height: 852, reduced: false), 0)
    }
    func testRevealAndSeen() {
        let l = StoryPageLayout(width: 393, height: 852, safeTop: 59, safeBottom: 34)
        XCTAssertFalse(l.revealed(top: 800, offset: 0)); XCTAssertTrue(l.revealed(top: 800, offset: 60)); XCTAssertTrue(l.revealed(top: 100, offset: 5000), "滑过去的不再藏回去")
        XCTAssertFalse(l.inFocus(top: 700, height: 33, offset: 0)); XCTAssertTrue(l.inFocus(top: 400, height: 33, offset: 0)); XCTAssertFalse(l.inFocus(top: 400, height: 33, offset: 390))
    }
    func testVoiceOrder() { XCTAssertEqual(StoryPageOrder.allCases.sorted { $0.priority > $1.priority }, [.bar, .title, .body, .next]) }
}
