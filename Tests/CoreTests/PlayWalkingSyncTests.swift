import XCTest
import Foundation
@testable import QuestifyCore

/// G1 play-shell: MP wave2 `utils/walking-sync.js` (parseCorridorBeats / resolveBeatLine / createWalkingSync).
final class PlayWalkingSyncTests: XCTestCase {
    private func beats(_ json: String) throws -> [PlayCorridorBeat] {
        PlayCorridorBeat.parse(try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)))
    }

    func testParseDefaultsAndDropsEmptyBeats() throws {
        let list = try beats("[{\"id\":\"a\",\"text\":\"看那座钟楼\",\"lat\":31.2,\"lng\":121.4},{\"id\":\"b\"},{\"triggerType\":\"dwell\",\"subtitle\":\"停一停\"}]")
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list[0].radiusM, 35)
        XCTAssertEqual(list[0].bearingTolerance, 55)
        XCTAssertEqual(list[0].trigger, .landmark)
        XCTAssertEqual(list[1].trigger, .dwell)
        XCTAssertEqual(list[1].id, "beat_2")
        XCTAssertEqual(list[1].dwellSec, 45)
    }

    func testLandmarkFiresOnceWithinRadius() throws {
        var sync = PlayWalkingSync(beats: try beats("[{\"id\":\"a\",\"text\":\"钟楼\",\"lat\":31.2,\"lng\":121.4}]"))
        let now = Date()
        XCTAssertNil(sync.update(latitude: 31.21, longitude: 121.4, heading: nil, progress: nil, now: now))
        XCTAssertEqual(sync.update(latitude: 31.2001, longitude: 121.4, heading: nil, progress: nil, now: now)?.text, "钟楼")
        XCTAssertNil(sync.update(latitude: 31.2, longitude: 121.4, heading: nil, progress: nil, now: now))
    }

    func testMisalignedHeadingUsesFallbackOrStripsDirectionWords() throws {
        let list = try beats("[{\"id\":\"a\",\"text\":\"在你的左手边，是老邮局\",\"bearing\":90,\"triggerType\":\"PROGRESS\",\"progressMin\":0.2},"
                             + "{\"id\":\"b\",\"text\":\"前方是桥\",\"fallbackText\":\"附近有座桥\",\"bearing\":0,\"triggerType\":\"PROGRESS\",\"progressMin\":0.2}]")
        var sync = PlayWalkingSync(beats: list)
        let now = Date()
        XCTAssertEqual(sync.update(latitude: nil, longitude: nil, heading: 270, progress: 0.5, now: now)?.text, "是老邮局")
        XCTAssertEqual(sync.update(latitude: nil, longitude: nil, heading: 180, progress: 0.5, now: now)?.text, "附近有座桥")
    }

    func testDwellNeedsStayingWithinTwelveMetres() throws {
        var sync = PlayWalkingSync(beats: try beats("[{\"id\":\"d\",\"text\":\"驻足\",\"triggerType\":\"DWELL\",\"dwellSec\":30}]"))
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertNil(sync.update(latitude: 31.2, longitude: 121.4, heading: nil, progress: nil, now: start))
        XCTAssertNil(sync.update(latitude: 31.2, longitude: 121.4, heading: nil, progress: nil, now: start.addingTimeInterval(20)))
        XCTAssertEqual(sync.update(latitude: 31.2, longitude: 121.4, heading: nil, progress: nil, now: start.addingTimeInterval(31))?.text, "驻足")
    }
}
