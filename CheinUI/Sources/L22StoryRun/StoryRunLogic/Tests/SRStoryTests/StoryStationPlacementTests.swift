import SRStory
import XCTest

final class StoryStationPlacementTests: XCTestCase {
    private let entries: [StoryStationPlacement.Reason] = [.resume, .pet, .bag, .history, .foreground]

    func testEveryEntryUsesTheWholeCardAndIgnoresScrollHistory() {
        let screens: [(Double, Double, Double, Double)] = [
            (320, 568, 20, 0), (375, 667, 20, 0), (393, 852, 59, 34),
            (568, 320, 0, 0), (667, 375, 0, 0), (852, 393, 0, 21)
        ]
        for (w, h, top, bottom) in screens {
            for scale in [0.82, 1, 3.12] {
                for pet in [false, true] {
                    let hud = StoryHudLayout(scale: scale).height(hasLabel: true, stacked: scale > 1)
                    var layout = StoryPageLayout(width: w, height: h, safeTop: top, safeBottom: bottom,
                                                 type: scale, sealed: true, hud: hud)
                    layout.dock = bottom + (pet ? layout.petHeight : 0)
                    let end = h - layout.stationInset
                    let room = end - layout.line
                    XCTAssertGreaterThan(room, 0)
                    XCTAssertGreaterThanOrEqual(layout.stationInset, layout.dock + 52)
                    for height in [room / 2, room, room + 0.5, 342 * scale, 709.25] {
                        var request = StoryStationPlacement()
                        var stops = [Double]()
                        // 回看展开了上文，卡在正文里的坐标和先前的滚动距离都不同。
                        for (index, reason) in entries.enumerated() {
                            let y = 953.25 + Double(index) * 137
                            let content = y + height + layout.stationInset
                            request.request(reason)
                            let seq = request.sequence
                            XCTAssertEqual(request.take(seq, reduced: false), false)
                            let offset = layout.stationOffset(top: y, cardHeight: height, contentHeight: content)
                            stops.append(y - offset)
                            XCTAssertEqual(y - offset, max(layout.line, end - height), accuracy: 0.001)
                            if height <= room { XCTAssertLessThanOrEqual(y + height - offset, end + 0.001) }
                            // 地图、距离和滚动事件不应在露出后重新消费请求。
                            XCTAssertNil(request.take(seq, reduced: false))
                        }
                        XCTAssertLessThanOrEqual(stops.max()! - stops.min()!, 2)
                    }
                }
            }
        }
    }

    func testAbsoluteLimitsAndExtraSpaceLeftByRemovedChoices() {
        let layout = StoryPageLayout(width: 375, height: 667, safeTop: 20, safeBottom: 0, dock: 150)
        XCTAssertEqual(layout.stationOffset(top: 200, cardHeight: 100, contentHeight: 502), 0)
        XCTAssertEqual(layout.stationOffset(top: 720, cardHeight: 100, contentHeight: 1600), 355)
        XCTAssertEqual(layout.stationOffset(top: 720, cardHeight: 100, contentHeight: 900), 233)
    }

    func testReplyScrollIsConsumedOnceAndCannotOutliveANewerEntry() {
        for reduced in [true, false] {
            var request = StoryStationPlacement()
            request.request(.reply)
            let seq = request.sequence
            XCTAssertEqual(request.take(seq, reduced: reduced), !reduced)
            XCTAssertNil(request.take(seq, reduced: reduced))
            request.request(.reply)
            let old = request.sequence
            request.request(.resize)
            XCTAssertNil(request.take(old, reduced: reduced))
            XCTAssertEqual(request.take(request.sequence, reduced: reduced), false)
        }
    }
}
