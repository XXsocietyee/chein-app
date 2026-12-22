import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// r17 #6 first-run arrival, mirrored from the mini program (`tests/unit/r17-l06-first-arrival.test.js`).
@available(macOS 14.0, *)
@MainActor final class PlayFirstArrivalTests: XCTestCase {
    private func snapshot(mode: Int = 1, extra: String = "", nodes: String) throws -> PlaySnapshot {
        try PlaySnapshot(scope: .activity(41), result: JSONDecoder().decode(PlayNodesResult.self, from: Data("""
        {"mode":\(mode),"playable":true,"registered":true\(extra),"nodes":[\(nodes)]}
        """.utf8)))
    }
    private let first = #"{"nodeId":11,"name":"1 · 外滩源","address":"圆明园路 1 号","latitude":31.24,"longitude":121.49,"chapterId":1,"done":false,"validationMethod":0}"#
    private let second = #"{"nodeId":12,"name":"2 · 外白渡桥","latitude":31.245,"longitude":121.491,"chapterId":2,"done":false,"validationMethod":0}"#

    func testStartStopIsTheFirstOpenPlaceOfThisChapterBeforeTheRunStarts() throws {
        let s = try snapshot(nodes: first + "," + second)
        XCTAssertEqual(PlayFirstArrival.startStop(snapshot: s, chapterID: 1)?.id, 11)
        XCTAssertNil(PlayFirstArrival.startStop(snapshot: s, chapterID: 2), "the start is not in chapter 2")
    }

    func testNoCardOnceStartedForDeskOrAltOrOutsideCityOrientation() throws {
        let started = try snapshot(nodes: first.replacingOccurrences(of: #""done":false"#, with: #""done":true"#) + "," + second)
        XCTAssertNil(PlayFirstArrival.startStop(snapshot: started, chapterID: 2), "run already started")
        let desk = try snapshot(extra: #","runStartMode":"DESK""#, nodes: first)
        XCTAssertNil(PlayFirstArrival.startStop(snapshot: desk, chapterID: 1), "desk start never walks to the start")
        let shopDay = try snapshot(mode: 2, nodes: first)
        XCTAssertNil(PlayFirstArrival.startStop(snapshot: shopDay, chapterID: 1))
        let noCoordinates = try snapshot(nodes: #"{"nodeId":11,"name":"x","chapterId":1,"done":false,"validationMethod":0}"#)
        XCTAssertNil(PlayFirstArrival.startStop(snapshot: noCoordinates, chapterID: 1))
    }

    func testWalkingMinutesAndNameUseTheMiniProgramRules() {
        XCTAssertEqual(PlayFirstArrival.walkMinutes(320), 4)
        XCTAssertEqual(PlayFirstArrival.walkMinutes(1234), 16)
        XCTAssertEqual(PlayFirstArrival.walkMinutes(0), 1)
        XCTAssertEqual(PlayFirstArrival.stopName("1 · 外滩源"), "外滩源")
        XCTAssertEqual(PlayFirstArrival.stopName("外滩源"), "外滩源")
    }

    func testServerTooFarKeepsTheLocalStartDistance() throws {
        let refusal = try XCTUnwrap(PlayCommandRefusal(envelope: JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"code":500,"msg":"离起点太远","errorCode":"ARRIVE_TOO_FAR","retryable":true,"intentNotExecuted":true,"arrivalReasonCode":"ARRIVE_TOO_FAR"}"#.utf8))))
        let failure = PlayArrivalFailure(nodeID: 11, refusal: refusal, snapshot: nil)
        XCTAssertEqual(PlayArrivalService.rejection(from: failure, startDistance: 1234).distanceMeters, 1230)
        XCTAssertNil(PlayArrivalService.rejection(from: failure).distanceMeters, "old callers unchanged")
        let accuracy = try XCTUnwrap(PlayCommandRefusal(envelope: JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"code":500,"msg":"m","errorCode":"ARRIVE_ACCURACY_LOW","retryable":true,"intentNotExecuted":true,"arrivalReasonCode":"ARRIVE_ACCURACY_LOW"}"#.utf8))))
        XCTAssertNil(PlayArrivalService.rejection(from: PlayArrivalFailure(nodeID: 11, refusal: accuracy, snapshot: nil), startDistance: 1234).distanceMeters)
    }
}
