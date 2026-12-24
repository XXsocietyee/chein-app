import SRCore
import SRSamples
import XCTest
@testable import SRStory

/// 答对了没点「继续」就退出、点了「继续」回故事、站前只留一张卡：都是「一站该画成什么样」。样例只用《最后一件失物》。
final class StoryWalkedTests: XCTestCase {
    private let every: [StoryStop.State] = [.open, .arrived, .checking, .locked("先走前面一站")]
    private func chapter(_ states: [StoryStop.State]) -> StoryChapter {
        StoryChapter(id: "1", number: 1, name: "失物柜台", blocks: [StoryBlock(id: "a", kind: .text("柜台的灯还亮着。"))]
            + states.enumerated().map { StoryBlock(id: "s\($0.offset + 1)", kind: .stop(StoryStop(id: $0.offset + 1, name: "第 \($0.offset + 1) 站", state: $0.element))) })
    }
    private func made(answered: [Int], now: Int) -> RunState {
        var run = Samples.run("走故事")
        run.answers = answered.map { .init(stop: $0, nodeId: "n\($0)", kind: "choice", payload: .null) }
        run.road = .init(now: now, over: false)
        return run
    }
    private func cards(_ c: StoryChapter) -> [Int] { c.blocks.compactMap(\.stop).filter { !$0.isDone }.map(\.id) }

    /// 服务器说这一站走完了，走站那一份还停在旧样子：进来就算过，不再摆出站卡；下一站照旧。
    func testAnAnsweredStopCountsAsSoonAsWeComeBack() {
        let run = made(answered: [1], now: 2)
        for old in every {
            let out = StoryWeave.walked([chapter([old, .open])], run: run)
            XCTAssertEqual(cards(out[0]), [2], "\(old)")
            XCTAssertEqual(StoryPageFlow.doneStops(out[0].blocks), [1]); XCTAssertEqual(out[0].blocks.map(\.id), ["a", "s1", "s2"], "一块不少，位置不动")
            // 接着上次：直接在故事里，不从开场来，也不挡着往下走
            var host = StoryHost(); host.landed(.on(run), chapters: out, finished: false, hasOpened: false); XCTAssertEqual(host.stage, .story)
            XCTAssertEqual(StoryPageFlow.hold(out[0].blocks, in: StoryRunSnapshot(.on(run), picked: nil, finished: false), last: false)?.id, 2)
        }
        // 已经带着答案的不改掉它
        let kept = chapter([.done(.text("收音机")), .open]); XCTAssertEqual(StoryWeave.walked([kept], run: run), [kept])
    }
    /// 点了「继续」那一刻起：重读回来以前、以后，这一站都不再是卡，不会又弹一下。
    func testTheOldCardNeverComesBackAfterContinue() {
        let before = made(answered: [], now: 1), after = made(answered: [1], now: 2)
        for old in every { for run in [before, after, nil] { XCTAssertFalse(cards(StoryWeave.walked([chapter([old, .open])], run: run, kept: [1])[0]).contains(1), "\(old)") } }
        XCTAssertEqual(cards(StoryWeave.walked([chapter([.open, .open])], run: before)[0]), [1, 2], "没做完的不动")
    }
    /// 站前只留一张卡：该去的那一站。
    func testOnlyOneStopCardAtATime() {
        for count in 1...5 { for now in 1...count {
            let run = made(answered: Array(1..<now), now: now), base = StoryWeave.walked([chapter(Array(repeating: .open, count: count))], run: run)[0]
            let out = StoryWeave.oneEntry(base, next: now, run: run)
            XCTAssertEqual(cards(out), [now], "\(count) 站，该去第 \(now) 站"); XCTAssertEqual(StoryPageFlow.doneStops(out.blocks).count, now - 1, "走完的都在")
        } }
        let run = made(answered: [], now: 9), two = chapter([.open, .open])
        XCTAssertEqual(cards(StoryWeave.oneEntry(two, next: 9, run: run)), [1], "该去的在别的章，这里也只留一张")
        XCTAssertEqual(StoryWeave.oneEntry(chapter([.done(.none), .done(.none)]), next: 9, run: run), chapter([.done(.none), .done(.none)]))
    }
    /// 没开掷骰：几张卡都在，什么都不收。
    func testWithoutDiceNothingChanges() {
        let two = chapter([.open, .locked(""), .arrived])
        XCTAssertEqual(StoryWeave.oneEntry(two, next: 1, run: nil), two); XCTAssertEqual(StoryWeave.walked([two], run: nil), [two])
    }

    // MARK: 照源码查的两条

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    /// 换页时最底下垫的是这套外观的底色，每一屏都盖在它上面，露不出系统的白。
    func testTheGroundIsAlwaysUnderEveryScreen() throws {
        let text = try source("Host/StoryRunView.swift")
        let ground = try XCTUnwrap(text.range(of: "(isEntering ? Color.black : Color(skin.ground)).ignoresSafeArea()")), screens = try XCTUnwrap(text.range(of: "screens.environment(\\.srHushed"))
        XCTAssertLessThan(ground.lowerBound, screens.lowerBound)
    }
    /// 掷骰这一局里没有「按桌面完成？」这一问，谈不上问两次。以后要加，先把「一局只问一次」一起做了。
    func testThereIsNoDeskQuestionInTheRun() throws {
        for path in ["Host/StoryRunView.swift", "Host/StoryRunSource.swift", "Story/Stop/StoryStopCard.swift", "Story/Page/StoryPageView.swift"] { XCTAssertFalse(try source(path).contains("按桌面"), path) }
    }
}
