import XCTest
@testable import QuestifyCore

final class QuestStationTriggerTests: XCTestCase {
    private typealias Trigger = QuestStationTrigger
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func snapshot(latitude: Double = 31, locked: Bool = false, scan: Bool = false) throws -> PlaySnapshot {
        let json = """
        {"playable":true,"nodes":[{"nodeId":7,"done":false,"locked":\(locked),
         "latitude":\(latitude),"longitude":121,"needScan":\(scan)}]}
        """
        return try PlaySnapshot(scope: .activity(41), result: JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8)))
    }

    private func gps(latitude: Double = 31, accuracy: Double = 10, age: Double = 0,
                     datum: RoamDeviceFix.Datum = .gcj02, heading: Double? = 359,
                     station: Double = 31, radius: Double = 50) throws -> Trigger.Hint {
        var rule = Trigger(nodeID: 7, ordered: false, methods: [.gps, .scan])
        rule.gps = (.gcj02, radius, 10)
        rule.direction = (1, 2)
        let point = try XCTUnwrap(RoamCoordinate(latitude: latitude, longitude: 121))
        let fix = try RoamDeviceFix(coordinate: point, accuracyMeters: accuracy, measuredAt: now.addingTimeInterval(-age), datum: datum)
        return rule.hint(in: try snapshot(latitude: station), method: .gps, attempts: 0, fix: fix, deviceNow: now, heading: heading)
    }

    func testStrictRadiusAccuracyAndFreshness() throws {
        XCTAssertEqual(try gps(age: 30), .canAttempt(.gps))
        XCTAssertEqual(try gps(age: 31), .refused(.staleLocation))
        XCTAssertEqual(try gps(age: -1), .refused(.staleLocation))
        XCTAssertEqual(try gps(accuracy: 10.1), .refused(.accuracyLow))
        XCTAssertEqual(try gps(latitude: 31.0005), .refused(.tooFar))
        XCTAssertEqual(try gps(radius: .infinity), .refused(.invalidRule))
        XCTAssertEqual(try gps(station: 91), .refused(.invalidLocation))
        XCTAssertEqual(try gps(datum: .wgs84), .refused(.datumMismatch))
        XCTAssertThrowsError(try gps(accuracy: .nan))
    }

    func testNoImplicitFallback() throws {
        var rule = Trigger(nodeID: 7, ordered: false, methods: [.gps, .scan])
        rule.gps = (.gcj02, 50, 10)
        let state = try snapshot()
        XCTAssertEqual(rule.hint(in: state, method: .gps, attempts: 0, deviceNow: now), .refused(.invalidLocation))
        XCTAssertEqual(rule.hint(in: state, method: .scan, attempts: 0), .canAttempt(.scan))
    }

    func testIndexedLookupFollowsVisibilityAcrossSnapshotsAndRejectsDuplicates() throws {
        func load(_ nodes: String) throws -> PlaySnapshot {
            let raw = Data(#"{"playable":true,"nodes":[\#(nodes)]}"#.utf8)
            return try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self, from: raw))
        }
        let a = try load(#"{"nodeId":7,"done":false},{"nodeId":9,"done":false}"#)
        let b = try load(#"{"nodeId":7,"done":false,"routeNodeState":"HIDDEN"},{"nodeId":9,"done":false}"#)
        XCTAssertEqual(a.visibleNode(id: 7)?.id, 7)
        XCTAssertNil(b.visibleNode(id: 7))
        XCTAssertEqual(b.visibleNode(id: 9), b.visibleNodes.first)
        XCTAssertThrowsError(try load(#"{"nodeId":7},{"nodeId":7}"#))
    }

    func testNorthWrap() throws {
        XCTAssertEqual(try gps(heading: 359), .canAttempt(.gps))
        XCTAssertEqual(try gps(heading: 358), .refused(.wrongDirection))
        XCTAssertEqual(try gps(heading: nil), .refused(.headingRequired))
        XCTAssertEqual(try gps(heading: .nan), .refused(.headingRequired))
    }

    func testAlternativeStillNeedsOrderAndAttempts() throws {
        var rule = Trigger(nodeID: 7, ordered: true, methods: [.scan, .indoor])
        rule.attemptLimit = 2
        let state = try snapshot()
        XCTAssertEqual(rule.hint(in: state, method: .scan, attempts: 1), .refused(.outOfOrder))
        XCTAssertEqual(rule.hint(in: state, method: .indoor, attempts: 1, nextNodeID: 8), .refused(.outOfOrder))
        XCTAssertEqual(rule.hint(in: state, method: .scan, attempts: 2, nextNodeID: 7), .refused(.attemptsExhausted))
        XCTAssertEqual(rule.hint(in: state, method: .scan, attempts: 1, nextNodeID: 7), .canAttempt(.scan))
    }

    func testUnorderedStillRespectsPlayLocksAndMethod() throws {
        let rule = Trigger(nodeID: 7, ordered: false, methods: [.indoor])
        XCTAssertEqual(rule.hint(in: try snapshot(), method: .indoor, attempts: 0, nextNodeID: 8), .canAttempt(.indoor))
        XCTAssertEqual(rule.hint(in: try snapshot(locked: true), method: .indoor, attempts: 0), .refused(.unavailable))
        XCTAssertEqual(rule.hint(in: try snapshot(scan: true), method: .indoor, attempts: 0), .refused(.methodUnavailable))
        XCTAssertEqual(rule.hint(in: try snapshot(), method: .scan, attempts: 0), .refused(.methodUnavailable))
    }

    func testServerWindowIncludesStartExcludesEnd() throws {
        var rule = Trigger(nodeID: 7, ordered: false, methods: [.scan])
        rule.startsAt = now
        rule.endsAt = now.addingTimeInterval(5)
        let state = try snapshot()
        let anchor = ServerClockAnchor(serverDate: now.addingTimeInterval(-1), uptime: 10)
        func hint(_ uptime: TimeInterval) -> Trigger.Hint {
            rule.hint(in: state, method: .scan, attempts: 0, clock: (anchor, uptime))
        }
        XCTAssertEqual(rule.hint(in: state, method: .scan, attempts: 0), .refused(.clockUnavailable))
        XCTAssertEqual(hint(9), .refused(.clockUnavailable))
        XCTAssertEqual(hint(10), .refused(.notStarted))
        XCTAssertEqual(hint(11), .canAttempt(.scan))
        XCTAssertEqual(hint(16), .refused(.ended))
    }
}
