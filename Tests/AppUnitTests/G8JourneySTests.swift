import XCTest
@testable import Questify

/// G8-journey sub-lane S: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey-parts/S.md).
@MainActor final class G8JourneySTests: XCTestCase {
    private func node(_ json: String) throws -> RoamNodeDetail { try JSONDecoder().decode(RoamNodeDetail.self, from: Data(json.utf8)) }
    private func record(_ json: String) throws -> RoamHistoryRecord { try JSONDecoder().decode(RoamHistoryRecord.self, from: Data(json.utf8)) }
    private func place(_ json: String) throws -> RoamPlace { try JSONDecoder().decode(RoamPlace.self, from: Data(json.utf8)) }

    func testTableNameIsStable() {
        XCTAssertEqual(G8JS.table, "ParityG8JourneyS")
    }

    // MP session index.js:173 `formatStartTime`: zero-padded HH:mm of the start; the native record's ts is its start.
    func testSessionHeaderStartTimeIsZeroPaddedHourMinute() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        // 2025-10-19 07:05:00 UTC
        let row = try record(#"{"ts":1760857500000,"durSec":4215}"#)
        XCTAssertEqual(RoamSessionParityHeader.startTime(row, timeZone: utc), "07:05")
        XCTAssertNil(RoamSessionParityHeader.startTime(try record(#"{"ts":0}"#), timeZone: utc))
    }

    // MP scene-roam-poi-detail wxml:38 `templateTitle || name || '—'`.
    func testPOINodeTitleFallsBackToDash() throws {
        XCTAssertEqual(G8JSPOINodeLines.title(try node(#"{"poiId":7,"name":"Gate","templateTitle":"Lantern quiz"}"#)), "Lantern quiz")
        XCTAssertEqual(G8JSPOINodeLines.title(try node(#"{"poiId":7,"name":"Gate"}"#)), "Gate")
        XCTAssertEqual(G8JSPOINodeLines.title(try node(#"{"poiId":7,"name":"  "}"#)), "—")
    }

    // MP wxml:41 / 45: photo brief only on a photo node; badge line only with a badge code, by completion.
    func testPOIPhotoBriefAndBadgeLine() throws {
        let photo = try node(#"{"poiId":7,"photoRequired":1,"photoRequireDesc":"Shoot the gate","badgeCode":"b1"}"#)
        XCTAssertEqual(G8JSPOINodeLines.photoBrief(photo), "Shoot the gate")
        XCTAssertEqual(G8JSPOINodeLines.badgeKey(photo), "g8js.poi.badge.todo")
        let done = try node(#"{"poiId":7,"completed":true,"badgeCode":"b1","photoRequireDesc":"Shoot"}"#)
        XCTAssertNil(G8JSPOINodeLines.photoBrief(done), "No brief without photoRequired")
        XCTAssertEqual(G8JSPOINodeLines.badgeKey(done), "g8js.poi.badge.done")
        XCTAssertNil(G8JSPOINodeLines.badgeKey(try node(#"{"poiId":7}"#)))
    }

    // MP wxml:80: 挑战已完成 when done, else the disabled 开始挑战.
    func testPOIStatusKeys() {
        XCTAssertEqual(G8JSPOINodeLines.statusKey(.completed), "g8js.poi.primary.completed")
        XCTAssertEqual(G8JSPOINodeLines.statusKey(.unavailable), "g8js.poi.primary.start")
    }

    // MP nearby/index.js:331 headerText.
    func testNearbyHeaderParts() {
        XCTAssertEqual(G8JSNearbyHeader.parts(teamsLoaded: true, teams: 0, places: 0, shops: 0, allLoaded: true), [.empty])
        XCTAssertEqual(G8JSNearbyHeader.parts(teamsLoaded: false, teams: 0, places: 0, shops: 0, allLoaded: true), [.base],
                       "Teams not read yet: no 0 支队伍 and no 0 个节点")
        XCTAssertEqual(G8JSNearbyHeader.parts(teamsLoaded: true, teams: 0, places: 0, shops: 0, allLoaded: false), [.base, .teams(0)])
        XCTAssertEqual(G8JSNearbyHeader.parts(teamsLoaded: true, teams: 2, places: 3, shops: 0, allLoaded: true),
                       [.base, .teams(2), .places(3)])
        XCTAssertEqual(G8JSNearbyHeader.parts(teamsLoaded: false, teams: 0, places: 0, shops: 4, allLoaded: false), [.base, .shops(4)])
    }

    // MP map-layers.js `poiKind`: type 2 is a shop, everything else a place.
    func testNearbyHeaderCountsSplitShops() throws {
        let items: [RoamMapItem] = [.place(try place(#"{"id":1,"name":"Shop","type":2}"#)),
                                    .place(try place(#"{"id":2,"name":"Node","type":1}"#))]
        let counts = G8JSNearbyHeader.counts(items)
        XCTAssertEqual(counts.places, 1)
        XCTAssertEqual(counts.shops, 1)
    }

    // MP kmText: only the km unit is spelled out.
    func testNearbyChineseRangeKeepsMetres() {
        XCTAssertEqual(G8JSNearbyHeader.chineseRange(500), "500 m")
    }
}
