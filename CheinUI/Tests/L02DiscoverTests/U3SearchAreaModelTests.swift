import Foundation
import Testing
@testable import L02Discover

/// u3 · search-area: when 搜这一片 shows (handoff/u3b/search-area.md).
struct U3SearchAreaModelTests {
    /// A 402 × 874 pt screen of the drawn map, centre at (x, y), `width` wide.
    private func view(_ x: Double = 0, _ y: Double = 0, width: Double = 402, height: Double = 874) -> U3SearchAreaViewport {
        U3SearchAreaViewport(x: x, y: y, width: width, height: height)!
    }

    /// Loaded at the origin, then moved to `to` and stopped at t = 10.
    private func moved(to target: U3SearchAreaViewport) -> U3SearchAreaModel {
        var model = U3SearchAreaModel()
        model.firstLoadFinished(view())
        model.camera(target, moving: true, now: 9)
        model.camera(target, moving: false, now: 10)
        return model
    }

    @Test func firstOpenNeverShowsBeforeTheFirstResults() {
        var model = U3SearchAreaModel()
        model.camera(view(1_000), moving: true, now: 1)
        model.camera(view(1_000), moving: false, now: 2)
        #expect(!model.showsButton(at: 5))
        #expect(model.tap(at: 5) == nil)
        model.firstLoadFinished(view(1_000))
        #expect(!model.showsButton(at: 6))
    }

    @Test func smallMoveDoesNotShow() {
        let model = moved(to: view(150, 100)) // 0.37 / 0.11 of a screen
        #expect(!model.movedEnough)
        #expect(!model.showsButton(at: 11))
    }

    @Test func farMoveShowsAfterTheMapStopsForThreeTenths() {
        let model = moved(to: view(260)) // 0.65 of a screen
        #expect(model.movedEnough)
        #expect(!model.showsButton(at: 10))
        #expect(!model.showsButton(at: 10.29))
        #expect(model.showsButton(at: 10.3))
        #expect(model.nextChange(after: 10) == 10 + U3SearchAreaModel.settleDelay)
    }

    @Test func zoomOfMoreThanOneStepShows() {
        #expect(!moved(to: view(width: 402 / 1.9, height: 874 / 1.9)).showsButton(at: 11)) // < 1 step in
        #expect(moved(to: view(width: 402 / 2.2, height: 874 / 2.2)).showsButton(at: 11)) // > 1 step in
        #expect(moved(to: view(width: 402 * 2.2, height: 874 * 2.2)).showsButton(at: 11)) // > 1 step out
    }

    @Test func neverShowsDuringADrag() {
        var model = moved(to: view(300))
        #expect(model.showsButton(at: 11))
        model.camera(view(320), moving: true, now: 12)
        #expect(!model.showsButton(at: 12))
        #expect(!model.showsButton(at: 20))
        #expect(model.tap(at: 20) == nil)
        model.camera(view(320), moving: false, now: 21)
        #expect(model.showsButton(at: 21.3))
    }

    @Test func tapSearchesTheCurrentAreaOnceAndFoundHidesTheButton() {
        var model = moved(to: view(300))
        #expect(model.tap(at: 11) == view(300))
        #expect(model.isSearching)
        #expect(model.showsButton(at: 11.5)) // the icon turns, the button stays while loading
        #expect(model.tap(at: 11.5) == nil) // no second read
        model.finish(.found(5), at: 12)
        #expect(!model.showsButton(at: 13))
        #expect(model.searched == view(300))
    }

    @Test func movingBackDoesNotSearchButCountsAsMoving() {
        var model = moved(to: view(300))
        _ = model.tap(at: 11)
        model.finish(.found(2), at: 12)
        model.camera(view(0), moving: false, now: 13) // 回到我的位置
        #expect(model.showsButton(at: 13.3))
        #expect(model.searched == view(300)) // nothing searched by itself
    }

    @Test func emptyKeepsTheButtonAndShowsTheNoticeForTwoSeconds() {
        var model = moved(to: view(300))
        _ = model.tap(at: 11)
        model.finish(.empty, at: 12)
        #expect(model.showsButton(at: 12))
        #expect(model.showsEmptyNotice(at: 13.9))
        #expect(!model.showsEmptyNotice(at: 14))
        #expect(model.showsButton(at: 30))
        #expect(model.searched == view(300))
        model.camera(view(310), moving: true, now: 31) // the next drag measures from the empty area
        model.camera(view(310), moving: false, now: 32)
        #expect(!model.showsButton(at: 33))
    }

    @Test func failedSearchKeepsTheButtonAndTheLastArea() {
        var model = moved(to: view(300))
        _ = model.tap(at: 11)
        model.finish(.failed, at: 12)
        #expect(model.phase == .failed)
        #expect(model.showsButton(at: 12))
        #expect(model.searched == view())
        #expect(model.tap(at: 13) == view(300)) // tap again to retry
    }

    @Test func afterAFailedSearchADragStillHidesItAndItComesBack() {
        var model = moved(to: view(300))
        _ = model.tap(at: 11)
        model.finish(.failed, at: 12)
        model.camera(view(305), moving: true, now: 13)
        #expect(!model.showsButton(at: 13))
        model.camera(view(305), moving: false, now: 14)
        #expect(model.showsButton(at: 14.3))
    }

    @Test func lateResultWithoutASearchIsIgnored() {
        var model = moved(to: view(300))
        model.finish(.found(3), at: 11)
        #expect(model.searched == view())
    }

    @Test func announcesOnce() {
        var model = moved(to: view(300))
        #expect(model.takeAnnouncement(at: 10.1) == false)
        #expect(model.takeAnnouncement(at: 10.3) == true)
        #expect(model.takeAnnouncement(at: 11) == false)
    }

    @Test func popsAtMostTwelveFortyMillisecondsApart() {
        #expect(U3SearchAreaModel.popDelay(index: 0) == 0)
        #expect(abs(U3SearchAreaModel.popDelay(index: 1) - 0.04) < 1e-9)
        #expect(U3SearchAreaModel.popDelay(index: 11) == U3SearchAreaModel.popDelay(index: 30))
    }

    @Test func requestClampsTheRadiusLikeTheOldSearch() {
        let city = U3SearchAreaRequest(viewport: U3SearchAreaViewport(x: 121.47, y: 31.23, width: 0.04, height: 0.06)!)!
        #expect(city.halfLatitudeSpan == 0.03)
        #expect(city.halfLongitudeSpan == 0.02)
        let wide = U3SearchAreaRequest(viewport: U3SearchAreaViewport(x: 121.47, y: 31.23, width: 3, height: 3)!)!
        #expect(wide.halfLatitudeSpan == U3SearchAreaRequest.maxHalfSpan)
        let tight = U3SearchAreaRequest(viewport: U3SearchAreaViewport(x: 121.47, y: 31.23, width: 0.001, height: 0.001)!)!
        #expect(tight.halfLongitudeSpan == U3SearchAreaRequest.minHalfSpan)
        #expect(wide.radiusMeters > city.radiusMeters)
        #expect(U3SearchAreaRequest(viewport: U3SearchAreaViewport(x: 0, y: 89, width: 1, height: 1)!) == nil)
        #expect(U3SearchAreaViewport(x: 0, y: 0, width: 0, height: 1) == nil)
    }
}
