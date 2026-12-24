import SRCore
import XCTest
@testable import SRStory

/// 小程序手机上测出来的几处，App 里钉住。
final class StoryWalkTests: XCTestCase {
    private func stop(_ id: Int, _ state: StoryStop.State) -> StoryBlock { StoryBlock(id: "s\(id)", kind: .stop(StoryStop(id: id, name: "旧物柜台", state: state))) }
    private func chapter(_ state: StoryStop.State) -> [StoryChapter] { [StoryChapter(id: "1", number: 1, name: "失物柜台", blocks: [stop(1, state)])] }

    // MARK: 点宠物头像

    func testTapBeforeThePetIsReadyIsRemembered() {
        var k = StoryPetKnock()
        XCTAssertFalse(k.tapped(isReady: false)); XCTAssertFalse(k.tapped(isReady: false)); XCTAssertTrue(k.isWaiting)
        XCTAssertTrue(k.ready(), "备好马上进"); XCTAssertFalse(k.ready(), "只进一次")
        XCTAssertTrue(k.tapped(isReady: true), "备好了一点就进"); XCTAssertFalse(k.ready())
        XCTAssertFalse(k.tapped(isReady: false)); k.drop(); XCTAssertFalse(k.ready(), "等的时候去开题了，这一下不算")
    }

    // MARK: 没开定位

    /// 没到的站点开，先去问到没到（没开定位的那一问在这一步里出），题不会先开；第一题也一样。
    func testArrivalIsAskedBeforeTheFirstQuestionOpens() {
        for state in [StoryStop.State.open, .checking] {
            XCTAssertEqual(StoryHost.step(1, in: chapter(state)), .arrive); XCTAssertEqual(StoryHost.step(1, in: chapter(state), fromPet: true), .none, "从宠物那边回来不替玩家报到站")
        }
        XCTAssertEqual(StoryHost.step(1, in: chapter(.arrived)), .open, "到了才开题")
    }

    // MARK: 按「继续」那一下的顶栏

    /// 多走完一站：进度的数和「已完成」从同一份正文里数出来，同时变；这一排的摆法不变，不左右跳。
    func testProgressAndDoneChangeTogether() {
        func done(_ all: [StoryChapter]) -> Int { all.reduce(0) { $0 + StoryPageFlow.doneStops($1.blocks).count } }
        XCTAssertEqual(done(chapter(.arrived)), 0); XCTAssertEqual(done(chapter(.done(.none))), 1)
        for width in [320.0, 375, 390, 430] { for scale in [1.0, 1.4, 3.1] { for buttons in 1...3 { for total in [3, 8, 9] {
            let bar = StoryHudLayout(scale: scale)
            let rows = (0...total).map { bar.stacks(width: width, label: "140 米", progress: StoryHudProgress(done: $0, total: total), buttons: buttons) }
            XCTAssertEqual(Set(rows).count, 1, "\(width) \(scale) \(buttons)")
        } } } }
    }

    // MARK: 图下沿的渐隐

    /// 3 倍屏上，图下沿从全实到全透明一共多少行像素；一级深浅占不到两行，看不出横条。
    func testPictureFadeHasNoBands() {
        for width in [320.0, 375, 390, 430] {
            let rows = width / StoryImageReveal.frame * (1 - StoryImageReveal.bottomFade) * 3
            XCTAssertLessThan(rows / 255, 2, "\(width)")
        }
    }
}
