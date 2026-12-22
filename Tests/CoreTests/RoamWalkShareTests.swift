import XCTest
@testable import QuestifyCore

/// ui-1 walk-share: trimming (by length, interpolated ends), places near the ends, audience rules, revoke-retry order.
final class RoamWalkShareTests: XCTestCase {
    private func p(_ lng: Double, _ lat: Double = 0) -> RoamHistoryPoint {
        RoamHistoryPoint(coordinate: RoamCoordinate(latitude: lat, longitude: lng)!)
    }
    private func record(session: Int? = 9001, track: String = #"[{"lat":0,"lng":0},{"lat":0,"lng":0.01}]"#,
                        pois: String = "[]") throws -> RoamHistoryRecord {
        let sid = session.map { #","serverSessionID":\#($0)"# } ?? ""
        let json = #"{"ts":1764400000000\#(sid),"photos":[],"pois":\#(pois),"track":\#(track)}"#
        return try JSONDecoder().decode(RoamHistoryRecord.self, from: Data(json.utf8))
    }

    // MARK: Trim by length

    func testPercentIsClampedTo10Through40() {
        XCTAssertEqual(RoamWalkShareTrim.clamp(0), 10)
        XCTAssertEqual(RoamWalkShareTrim.clamp(25), 25)
        XCTAssertEqual(RoamWalkShareTrim.clamp(90), 40)
        XCTAssertEqual(RoamWalkShareTrim.defaultPercent, 10)
    }

    func testTrimCutsEachEndByLengthNotBySampleCount() throws {
        // Uneven sampling: three points crowd the first metre, one long segment after.
        let track = [p(0), p(0.0001), p(0.0002), p(0.01)]
        let r = try XCTUnwrap(RoamWalkShareTrim.trim(track, percent: 20))
        XCTAssertEqual(r.startMeters, r.totalMeters * 0.2, accuracy: 0.001)
        XCTAssertEqual(r.endMeters, r.totalMeters * 0.8, accuracy: 0.001)
        XCTAssertEqual(r.track.first!.lng, 0.002, accuracy: 1e-6)
        XCTAssertEqual(r.track.last!.lng, 0.008, accuracy: 1e-6)
    }

    func testEndsAreInterpolatedInsideTheSegment() throws {
        let r = try XCTUnwrap(RoamWalkShareTrim.trim([p(0), p(0.01)], percent: 10))
        XCTAssertEqual(r.track.count, 2)
        XCTAssertEqual(r.track[0].lng, 0.001, accuracy: 1e-7)
        XCTAssertEqual(r.track[1].lng, 0.009, accuracy: 1e-7)
    }

    func testBelowMinimumStillTrimsTenPercent() throws {
        let r = try XCTUnwrap(RoamWalkShareTrim.trim([p(0), p(0.01)], percent: 3))
        XCTAssertEqual(r.track[0].lng, 0.001, accuracy: 1e-7)
    }

    func testNoUsableLengthIsNil() {
        XCTAssertNil(RoamWalkShareTrim.trim([], percent: 10))
        XCTAssertNil(RoamWalkShareTrim.trim([p(1)], percent: 10))
        XCTAssertNil(RoamWalkShareTrim.trim([p(1), p(1)], percent: 10))
    }

    // MARK: Places near the ends

    func testPlaceInsideATrimmedEndLosesCoordinates() throws {
        let track = [p(0), p(0.01)]
        let r = try XCTUnwrap(RoamWalkShareTrim.trim(track, percent: 20))
        XCTAssertFalse(RoamWalkShareTrim.keepsCoordinates(p(0.001, 0.0001), of: track, trim: r)) // 10 % from start
        XCTAssertFalse(RoamWalkShareTrim.keepsCoordinates(p(0.0095), of: track, trim: r))        // 5 % from end
        XCTAssertTrue(RoamWalkShareTrim.keepsCoordinates(p(0.005, 0.0002), of: track, trim: r))  // middle, off the line
    }

    func testPayloadDropsCoordinatesOfPlacesInTrimmedEndsOnly() throws {
        let rec = try record(pois: #"[{"name":"家门口","lat":0,"lng":0.0005},{"name":"中间","lat":0,"lng":0.005}]"#)
        let body = RoamShareSnapshotPublisher.payload(rec, includeRoute: true, routeName: nil, trimPercent: 10)
        let pois = try XCTUnwrap(body["pois"] as? [[String: Any]])
        XCTAssertNil(pois[0]["lat"]); XCTAssertNil(pois[0]["lng"])
        XCTAssertEqual(pois[1]["lng"] as? Double, 0.005)
        let track = try XCTUnwrap(body["track"] as? [[String: Double]])
        XCTAssertEqual(track.first?["lng"] ?? -1, 0.001, accuracy: 1e-7)
    }

    func testPayloadWithoutTrimPercentKeepsTheOldBehaviour() throws {
        let rec = try record(pois: #"[{"name":"家门口","lat":0,"lng":0.0005}]"#)
        let body = RoamShareSnapshotPublisher.payload(rec, includeRoute: true, routeName: nil)
        let pois = try XCTUnwrap(body["pois"] as? [[String: Any]])
        XCTAssertEqual(pois[0]["lng"] as? Double, 0.0005)
    }

    // MARK: Audience and image-only reasons

    func testOnlyMeNeverMakesALink() async {
        var published = 0
        let flow = RoamWalkShareFlow(isPending: { false }, setPending: { _ in }, revoke: { true },
                                     publish: { _ in published += 1; return .ready(String(repeating: "a", count: 32)) })
        let outcome = await flow.share(audience: .onlyMe, trimPercent: 10)
        XCTAssertEqual(outcome, .imageOnly)
        XCTAssertEqual(published, 0)
        XCTAssertTrue(RoamWalkShareAudience.withLink.makesLink)
        XCTAssertEqual(RoamWalkShareAudience.allCases, [.withLink, .onlyMe])
    }

    func testImageOnlyReasons() throws {
        XCTAssertEqual(RoamWalkShareImageOnly.reason(signedIn: false, record: try record()), .signedOut)
        XCTAssertEqual(RoamWalkShareImageOnly.reason(signedIn: true, record: try record(session: nil)), .noSession)
        XCTAssertEqual(RoamWalkShareImageOnly.reason(signedIn: true, record: try record(track: "[]")), .trackExpired)
        XCTAssertNil(RoamWalkShareImageOnly.reason(signedIn: true, record: try record()))
    }

    // MARK: Revoke retry order

    func testPendingRevokeRunsBeforeThePublish() async {
        var log: [String] = []
        var pending = true
        let flow = RoamWalkShareFlow(isPending: { pending }, setPending: { pending = $0; log.append("mark \($0)") },
                                     revoke: { log.append("revoke"); return true },
                                     publish: { pct in log.append("publish \(pct)"); return .ready(String(repeating: "b", count: 32)) })
        let outcome = await flow.share(audience: .withLink, trimPercent: 55)
        XCTAssertEqual(outcome, .link(String(repeating: "b", count: 32)))
        XCTAssertEqual(log, ["revoke", "mark false", "publish 40"])
        XCTAssertFalse(pending)
    }

    func testFailedPendingRevokeMakesNoNewLink() async {
        var published = false
        var pending = true
        let flow = RoamWalkShareFlow(isPending: { pending }, setPending: { pending = $0 }, revoke: { false },
                                     publish: { _ in published = true; return .failed })
        let outcome = await flow.share(audience: .withLink, trimPercent: 10)
        XCTAssertEqual(outcome, .revokeStillPending)
        XCTAssertFalse(published)
        XCTAssertTrue(pending)
    }

    /// The older share rows (fixed clip) go through the same step: revoke first, no link when it still fails.
    func testOlderPublishPathRetriesThePendingRevokeFirst() async {
        var log: [String] = []
        var pending = true
        var revokeWorks = false
        let flow = RoamWalkShareFlow(isPending: { pending }, setPending: { pending = $0 },
                                     revoke: { log.append("revoke"); return revokeWorks }, publish: { _ in .failed })
        let blocked = await flow.publishAfterPendingRevoke { log.append("publish"); return .ready(String(repeating: "c", count: 32)) }
        XCTAssertEqual(blocked, .revokeStillPending)
        XCTAssertEqual(log, ["revoke"])
        revokeWorks = true
        let made = await flow.publishAfterPendingRevoke { log.append("publish"); return .ready(String(repeating: "c", count: 32)) }
        XCTAssertEqual(made, .link(String(repeating: "c", count: 32)))
        XCTAssertEqual(log, ["revoke", "revoke", "publish"])
        XCTAssertFalse(pending)
        let none = await flow.publishAfterPendingRevoke { log.append("publish"); return .failed }
        XCTAssertEqual(none, .failed)
        XCTAssertEqual(log, ["revoke", "revoke", "publish", "publish"])
    }

    func testStopAllMarksBeforeAndClearsOnlyOnSuccess() async {
        var marks: [Bool] = []
        let ok = RoamWalkShareFlow(isPending: { false }, setPending: { marks.append($0) }, revoke: { true }, publish: { _ in .failed })
        let okResult = await ok.stopAll()
        XCTAssertTrue(okResult)
        XCTAssertEqual(marks, [true, false])
        marks = []
        let bad = RoamWalkShareFlow(isPending: { false }, setPending: { marks.append($0) }, revoke: { false }, publish: { _ in .failed })
        let badResult = await bad.stopAll()
        XCTAssertFalse(badResult)
        XCTAssertEqual(marks, [true])
    }
}
