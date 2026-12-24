import SRCore
import SRSamples
import XCTest
@testable import SRStory

final class StoryNetWatchTests: XCTestCase {
    func testOnlyTheMomentItComesBackCounts() {
        var w = StoryNetWatch()
        XCTAssertEqual([true, true, false, false, true, true].map { w.heard($0) }, [false, false, false, false, true, false], "一进来就通着不算，一直通着不算")
        w = StoryNetWatch()
        XCTAssertEqual([false, true, false, true].map { w.heard($0) }, [false, true, false, true], "断网、通、断网、通：两回")
    }

    func testComingBackToTheAppLooksOnce() {
        var w = StoryNetWatch(); _ = w.heard(false)
        XCTAssertTrue(w.returned(true)); XCTAssertFalse(w.heard(true), "前台已经算过，系统随后又报一次不再算")
        XCTAssertFalse(w.returned(false)); XCTAssertTrue(w.heard(true))
    }

    /// 没开掷骰的主题，网断网通都什么也不多做。
    func testThemeWithoutDiceDoesNothingExtra() {
        for blank in [true, false] { XCTAssertEqual(StoryNetWatch.duty(.off, isBlank: blank), .none) }
        XCTAssertEqual(StoryNetWatch.duty(nil, isBlank: true), .enter)
        XCTAssertEqual(StoryNetWatch.duty(.on(Samples.run("走故事")), isBlank: true), .enter)
        XCTAssertEqual(StoryNetWatch.duty(.on(Samples.run("走故事")), isBlank: false), .answer)
    }

    /// 自动交和手点撞在一起：桌子上同一个编号只发一份，两边等到同一个结果；离开以后不再发。
    @MainActor func testAutoAndTapShareOneTrip() async {
        let desk = StoryErrandDesk<String>(), run = StoryRunKey(account: "样例", run: "甲")
        var sent = 0, held: CheckedContinuation<Void, Never>?, got: [String?] = []
        for _ in 0..<2 {
            Task { @MainActor in
                got.append(await desk.run("第一份", place: { run }, keeps: { _ in true }) { sent += 1; await withCheckedContinuation { held = $0 }; return "对" })
            }
        }
        for _ in 0..<40 { await Task.yield() }
        XCTAssertEqual(sent, 1)
        desk.leave(); for _ in 0..<40 { await Task.yield() }
        XCTAssertEqual(got, [nil, nil])
        held?.resume(); for _ in 0..<40 { await Task.yield() }
        XCTAssertEqual(sent, 1); XCTAssertEqual(got, [nil, nil], "离开以后回来的不要")
    }
}
