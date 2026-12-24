import SRCore
import XCTest
@testable import SRStory

/// 答对、按「继续」回到故事：新的一段在屏里，最后一站停到结尾那颗骰子跟前，不跳章。
final class PageBackTests: XCTestCase {
    private func text(_ id: String) -> StoryBlock { StoryBlock(id: id, kind: .text("灯又亮了。")) }
    private func stop(_ id: Int, done: Bool) -> StoryBlock { StoryBlock(id: "s\(id)", kind: .stop(StoryStop(id: id, name: "旧物柜台", state: done ? .done(.none) : .open))) }
    private func layouts(_ go: (StoryPageLayout, String) -> Void) {
        for (w, h, top) in [(320.0, 568.0, 20.0), (375, 667, 20), (390, 844, 47), (430, 932, 59)] { for type in [1.0, 3.12] { for dock in [0, StoryPageLayout.petDock] {
            go(StoryPageLayout(width: w, height: h, safeTop: top, safeBottom: 34, type: type, dock: dock), "\(w) \(type) \(dock)")
        } } }
    }

    func testWhatComesNext() {
        let blocks = [text("a"), stop(1, done: true), text("b"), stop(2, done: false)]
        func ahead(_ b: [StoryBlock], _ id: Int, hold: StoryHold? = nil, last: Bool = false, dice: Bool = true) -> String? { StoryPageBack.ahead(after: id, blocks: b, hold: hold, isLast: last, hasDice: dice, next: "next") }
        XCTAssertEqual(ahead(blocks, 1, hold: .stop(StoryStop(id: 2, name: "", state: .open))), "b")
        XCTAssertEqual(ahead([stop(2, done: true)], 2), "next", "后面没有字，就是下一章的名字")
        XCTAssertEqual(ahead([stop(2, done: true), text("c")], 2, last: true), "next", "最后一站：结尾那颗骰子")
        XCTAssertEqual(ahead([stop(2, done: true), text("c")], 2, hold: .die, last: true), "c", "路上那颗还没掷，先看新的一段")
        XCTAssertNil(ahead(blocks, 1, dice: false), "没开掷骰的主题照旧"); XCTAssertNil(ahead(blocks, 9))
    }
    func testNewParagraphIsOnScreen() {
        layouts { l, tag in
            for markHeight in [40.0, 500] { for height in [80.0, 300, 2000] {
                let mark = 3000.0, top = mark + markHeight
                let y = StoryPageBack.offset(mark: mark, ahead: StoryRowFrame(id: "b", top: top, height: height), isNext: false, end: 9000, layout: l)
                XCTAssertGreaterThanOrEqual(y, mark - StoryPageLayout.backTop, "只往下 " + tag)
                XCTAssertGreaterThanOrEqual(top - y, l.line - 0.01, "开头不压在顶栏后面 " + tag)
                if height <= l.height - l.fadeBottom - l.line { XCTAssertLessThanOrEqual(top + height - y, l.height - l.fadeBottom + 0.01, "整段看得见 " + tag) }
                else { XCTAssertLessThan(top - y, l.height - l.fadeBottom, "开头看得见 " + tag) }
            } }
        }
    }
    func testLastStopBringsTheDieIntoViewButNotToTheEnd() {
        layouts { l, tag in
            for story in [100.0, 1500] {
                let mark = 2000.0, die = mark + 40 + story + l.tail - l.nextBottom - 64, end = die + 64 + l.nextBottom - l.height
                let y = StoryPageBack.offset(mark: mark, ahead: StoryRowFrame(id: "next", top: die, height: 64), isNext: true, end: end, layout: l)
                XCTAssertLessThan(y, end - 3, "不滑到底，不会自己进 " + tag); XCTAssertLessThan(die + 64 - y, l.height - l.fadeEnd, "骰子在控件上面 " + tag); XCTAssertGreaterThan(die - y, l.fadeTop, tag)
                XCTAssertGreaterThanOrEqual(l.progress(nextTop: die - y, rest: die - end), 0.899, tag)
            }
        }
    }
    /// 上面补了字、图才下来：记号和后面那段一起挪，页面跟着挪一样多。
    func testLateWordsAndPicturesMoveThePageAlong() {
        layouts { l, tag in
            func at(_ shift: Double) -> Double { StoryPageBack.offset(mark: 900 + shift, ahead: StoryRowFrame(id: "b", top: 1400 + shift, height: 120), isNext: false, end: 9000, layout: l) }
            XCTAssertEqual(at(260) - at(0), 260, accuracy: 1e-9, tag)
        }
    }
    /// 第 2 章最后一题做完，还在第 2 章。
    func testFinishingTheLastQuestionStaysInItsChapter() {
        let chapters = [StoryChapter(id: "1", number: 1, name: "失物柜台", blocks: [stop(1, done: true)]), StoryChapter(id: "2", number: 2, name: "没寄出的明信片", blocks: [text("a"), stop(2, done: false)]),
                        StoryChapter(id: "3", number: 3, name: "熄灯以后", blocks: [stop(3, done: false)])]
        var host = StoryHost()
        host.landed(.off, chapters: chapters, finished: false, hasOpened: true); XCTAssertEqual(host.chapter, 1)
        host.openStop(2); XCTAssertEqual(host.cover, .stop(2)); host.closed(nil); host.changed(nil)
        XCTAssertEqual(host.stage, .story); XCTAssertEqual(host.chapter, 1); XCTAssertNil(host.cover)
    }
}
