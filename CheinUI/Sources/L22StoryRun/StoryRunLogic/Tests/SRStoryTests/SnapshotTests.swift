import SRCore
import SRSamples
@testable import SRStory
import XCTest

/// 服务器的一局换成故事页要看的几样。
final class SnapshotTests: XCTestCase {
    func testEverySampleMapsWithoutGuessing() {
        for (name, snapshot) in Samples.all {
            let page = StoryRunSnapshot(snapshot, picked: "mian", finished: false)
            guard let run = snapshot.run else {
                XCTAssertNil(page.phase, name); XCTAssertNil(page.vitals, name); XCTAssertFalse(page.finished, name); XCTAssertEqual(page.pet, .mian, name)
                continue
            }
            XCTAssertEqual(page.phase, run.phase, name); XCTAssertEqual(page.vitals, run.stat, name)
            XCTAssertEqual(page.rollable?.rawValue ?? "", run.canRoll, name); XCTAssertEqual(page.pet, run.pet ?? .mian, name)
            XCTAssertEqual(page.finished, run.phase == .done, name); XCTAssertEqual(page.mid, run.mid, name)
        }
    }
    func testShownIsFaceAtStartAndTotalLater() {
        XCTAssertEqual(DieResult(kind: .start, n: 14, need: 11, total: 17, ok: true).shown, 14)
        XCTAssertEqual(DieResult(kind: .mid, n: 12, need: 16, total: 19, ok: true).shown, 19)
        XCTAssertEqual(DieResult(shown: 20, need: 22, ok: true, lucky: false).crit, true)
    }
}
