import XCTest
import SRCore
@testable import SRStory

final class CueTargetTests: XCTestCase {
    private func chapter(_ kinds: StoryBlock.Kind...) -> StoryChapter {
        StoryChapter(id: "t", number: 1, name: "t", blocks: kinds.enumerated().map { StoryBlock(id: "b\($0.offset)", kind: $0.element) })
    }
    private func stop(_ id: Int, _ state: StoryStop.State) -> StoryBlock.Kind { .stop(StoryStop(id: id, name: "站", state: state)) }
    private let run = StorySample.snapshot()
    private let words = StoryBlock.Kind.text("一句话。")
    private let entry = StoryBlock.Kind.rollEntry(label: "看看")
    private let side = StoryBlock.Kind.side(StorySample.side())
    private func isChecking(_ chapter: StoryChapter) -> Bool {
        chapter.blocks.contains { if case .stop(let stop) = $0.kind { stop.state == .checking } else { false } }
    }

    /// 样例的每一刻、每一种屏幕位置：等待时没有目标，其余时候恰好一个，而且真的落在章节里。
    func testEveryMomentHasExactlyOneTargetUnlessWaiting() {
        var seen = Set<String>()
        for moment in StorySample.moments {
            let blocks = moment.chapter.blocks
            var windows: [Set<String>] = [[]]
            for start in blocks.indices { for size in 1...4 { windows.append(Set(blocks[start..<min(start + size, blocks.count)].map(\.id))) } }
            for busy in [moment.busy, true] {
                let waiting = !moment.snapshot.finished && (busy || isChecking(moment.chapter))
                for window in windows {
                    let target = StoryCue.current(chapter: moment.chapter, snapshot: moment.snapshot, busy: busy, visible: window)
                    let phase = StoryCue.phase(chapter: moment.chapter, snapshot: moment.snapshot, busy: busy, visible: window)
                    XCTAssertEqual(target == nil, waiting, moment.id)
                    if case .waiting = phase { XCTAssertTrue(waiting, moment.id) } else { XCTAssertFalse(waiting, moment.id) }
                    guard let target else { continue }
                    let hits = blocks.filter { target.points(at: $0) }.count
                    switch target {
                    case .readOn: XCTAssertEqual(hits, 0, moment.id); seen.insert("read")
                    case .nextChapter: XCTAssertEqual(hits, 0, moment.id); seen.insert("next")
                    case .openCard: XCTAssertEqual(hits, 0, moment.id); XCTAssertTrue(moment.snapshot.finished); seen.insert("card")
                    case .goToStop: XCTAssertEqual(hits, 1, moment.id); seen.insert("go")
                    case .answerStop: XCTAssertEqual(hits, 1, moment.id); seen.insert("answer")
                    case .roll: XCTAssertEqual(hits, 1, moment.id); seen.insert("roll")
                    case .side: XCTAssertEqual(hits, 1, moment.id); seen.insert("side")
                    }
                }
            }
        }
        XCTAssertEqual(seen, ["read", "next", "card", "go", "answer", "roll", "side"], "样例要走到每一种目标")
    }

    func testFixedSignatureAgreesWithNoPosition() {
        for moment in StorySample.moments {
            XCTAssertEqual(StoryCue.current(chapter: moment.chapter, snapshot: moment.snapshot, busy: moment.busy),
                           StoryCue.current(chapter: moment.chapter, snapshot: moment.snapshot, busy: moment.busy, visible: []))
        }
    }

    func testMainlineOrder() {
        func now(_ c: StoryChapter, _ s: StoryRunSnapshot? = nil) -> StoryCue.Target? { StoryCue.current(chapter: c, snapshot: s ?? run, busy: false) }
        var canRoll = run; canRoll.rollable = .mid
        XCTAssertEqual(now(chapter(words, stop(1, .open), stop(2, .open))), .goToStop(1))
        XCTAssertEqual(now(chapter(stop(1, .open), stop(2, .arrived))), .answerStop(2), "人已经到了的那一站最先")
        XCTAssertEqual(now(chapter(stop(1, .done(.none)), words, entry, stop(2, .open)), canRoll), .roll(blockID: "b2"))
        XCTAssertEqual(now(chapter(stop(1, .open), entry)), .goToStop(1))
        XCTAssertEqual(now(chapter(stop(1, .done(.none)), words)), .nextChapter)
        XCTAssertEqual(now(chapter(words)), .nextChapter)
        XCTAssertEqual(now(chapter()), .nextChapter)
        XCTAssertEqual(now(chapter(words, stop(1, .locked("还没开门")))), .readOn)
    }

    func testSideNeverBlocksTheMainline() {
        let c = chapter(stop(1, .done(.none)), side, words, stop(2, .open), words)
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false), .goToStop(2))
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b0", "b1"]), .side("side"))
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b1", "b2", "b3"]), .goToStop(2))
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b2"]), .readOn)
        let end = chapter(stop(1, .done(.none)), side)
        XCTAssertEqual(StoryCue.current(chapter: end, snapshot: run, busy: false), .nextChapter)
        XCTAssertEqual(StoryCue.current(chapter: end, snapshot: run, busy: false, visible: ["b0", "b1"]), .side("side"), "支线是最后一块也轮得到")
        let done = chapter(stop(1, .done(.none)), .side(StorySample.side(done: true)))
        XCTAssertEqual(StoryCue.current(chapter: done, snapshot: run, busy: false, visible: ["b1"]), .nextChapter)
        XCTAssertEqual(StoryCue.current(chapter: done, snapshot: run, busy: false, visible: ["b0"]), .readOn)
    }

    func testReadOnUntilTheThingIsOnScreen() {
        let c = chapter(words, words, stop(1, .open), words)
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b0"]), .readOn)
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b1", "b2"]), .goToStop(1))
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["b3"]), .goToStop(1), "滑过头了也还是它")
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: run, busy: false, visible: ["不认识的块"]), .goToStop(1))
    }

    /// 分支：到不了的站还锁着，也不会没事可做。
    func testUnreachableStopStillLeavesSomethingToDo() {
        let c = chapter(stop(1, .done(.none)), stop(2, .locked("先去柜台")), stop(3, .done(.none)))
        var s = run
        s.road = RunState.Road(now: 0, over: true); XCTAssertEqual(StoryCue.current(chapter: c, snapshot: s, busy: false), .nextChapter)
        s.road = RunState.Road(now: 2, over: false); XCTAssertEqual(StoryCue.current(chapter: c, snapshot: s, busy: false), .readOn)
    }

    func testRollOnlyWhenTheServerSaysSo() {
        let c = chapter(stop(1, .done(.none)), entry)
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: StorySample.noDice, busy: false), .nextChapter)
        var rolled = run; rolled.mid = StorySample.midLost
        XCTAssertEqual(StoryCue.current(chapter: c, snapshot: rolled, busy: false), .nextChapter)
    }

    func testWaitingNamesTheStopAndFinishedStopsDemonstrating() {
        let c = chapter(stop(1, .checking), stop(2, .open))
        XCTAssertEqual(StoryCue.phase(chapter: c, snapshot: run, busy: false), .waiting(stopID: 1))
        XCTAssertEqual(StoryCue.phase(chapter: chapter(stop(2, .open)), snapshot: run, busy: true), .waiting(stopID: nil))
        let over = StorySample.won()
        XCTAssertEqual(StoryCue.phase(chapter: c, snapshot: over, busy: true), .over)
        XCTAssertFalse(StoryCue.demonstrates(StoryCue.current(chapter: c, snapshot: over, busy: false), snapshot: over))
        XCTAssertTrue(StoryCue.demonstrates(.goToStop(2), snapshot: run))
        XCTAssertFalse(StoryCue.demonstrates(nil, snapshot: run))
    }

    func testEndingReadsThenCard() {
        for ending in StorySample.endings() {
            let last = ending.blocks.last!.id
            XCTAssertEqual(StoryCue.current(ending: ending, snapshot: run, busy: false, visible: [last]), .openCard)
            XCTAssertEqual(StoryCue.current(ending: ending, snapshot: run, busy: false), .openCard)
            XCTAssertNil(StoryCue.current(ending: ending, snapshot: run, busy: true))
            if ending.blocks.count > 1 {
                XCTAssertEqual(StoryCue.current(ending: ending, snapshot: run, busy: false, visible: [ending.blocks[0].id]), .readOn)
            }
        }
    }

    func testEventsMatchTargets() {
        XCTAssertNil(StoryCue.Target.readOn.event)
        XCTAssertEqual(StoryCue.Target.goToStop(3).event, .openStop(3))
        XCTAssertEqual(StoryCue.Target.answerStop(3).event, .openStop(3))
        XCTAssertEqual(StoryCue.Target.roll(blockID: "r").event, .roll(blockID: "r"))
        XCTAssertEqual(StoryCue.Target.side("s").event, .openSide("s"))
        XCTAssertEqual(StoryCue.Target.nextChapter.event, .nextChapter())
        XCTAssertEqual(StoryCue.Target.openCard.event, .openCard)
    }
}
