import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// r17 L12 finish loop + D8 end countdown. Synthetic payloads shaped like `PlayerRunReportVO` and `/api/play/nodes`.
final class PostGameFinishLoopTests: XCTestCase {
    private func report(_ extra: String, runState: String = "COMPLETED") throws -> PostGameRunReport {
        try XCTUnwrap(PostGameRunReport.decode(Data(#"{"topicId":9,"runState":"\#(runState)","scopeKind":"RUN","completionKind":"LEGITIMATE_COMPLETION",\#(extra)}"#.utf8)))
    }

    func testCompletedRunReadsRatingGridGalleryAndNextRoute() throws {
        let loop = try XCTUnwrap(report(#"""
        "rating":{"grade":"A","percent":76},
        "shareGrid":{"cells":["PERFECT","HINTED","REVEALED","SKIPPED","DONE","BOGUS"],"text":"城瘾 · 路线\n🟩🟨🟧⬜🟦","rewarded":false},
        "endingGallery":{"items":[{"id":"good","achieved":true,"title":"好结局","sharePercent":25},{"id":"bad","achieved":false,"title":"剧透","sharePercent":75}],"sampleShown":true},
        "nextRoute":{"topicId":105,"title":"下一条","cover":"https://cdn.invalid/a.jpg","meta":"大学路","price":29,
                     "offer":{"percentOff":20,"price":23.2,"expiresAt":"2026-12-23 09:30:00"}}
        """#).finishLoop)
        XCTAssertEqual(loop.rating, .init(grade: "A", percent: 76))
        XCTAssertEqual(loop.grid?.cells, [.perfect, .hinted, .revealed, .skipped, .done])
        XCTAssertEqual(loop.grid?.text, "城瘾 · 路线\n🟩🟨🟧⬜🟦")
        XCTAssertEqual(loop.gallery?.achieved, 1)
        XCTAssertEqual(loop.gallery?.items[0].title, "好结局")
        XCTAssertNil(loop.gallery?.items[1].title, "an unachieved ending is a silhouette, whatever the server sent")
        XCTAssertEqual(loop.gallery?.items[1].sharePercent, 75)

        let next = try XCTUnwrap(loop.nextRoute)
        let now = try XCTUnwrap(PlayEndCountdown.date("2026-12-21 12:00:00"))
        XCTAssertEqual(next.topicID, 105)
        XCTAssertEqual(next.shownPrice(now: now), Decimal(string: "23.2"))
        XCTAssertEqual(next.discountTenths(now: now), "8")
        XCTAssertEqual(next.hoursLeft(now: now), 46)
        let later = try XCTUnwrap(PlayEndCountdown.date("2026-12-24 12:00:00"))
        XCTAssertEqual(next.shownPrice(now: later), 29, "an expired offer shows the list price")
        XCTAssertNil(next.discountTenths(now: later))
    }

    func testSharesHiddenBelowSampleAndSingleEndingHasNoGallery() throws {
        let hidden = try report(#""endingGallery":{"items":[{"id":"a","achieved":true,"title":"A","sharePercent":40},{"id":"b","achieved":false}],"sampleShown":false}"#)
        XCTAssertNil(hidden.finishLoop?.gallery?.items[0].sharePercent)
        XCTAssertNil(try report(#""endingGallery":{"items":[{"id":"a","achieved":true}],"sampleShown":true}"#).finishLoop)
    }

    func testNotCompletedOrUnscoredRunsCarryNoFinishLoop() throws {
        XCTAssertNil(try report(#""rating":{"grade":"S","percent":99}"#, runState: "IN_PROGRESS").finishLoop)
        XCTAssertNil(try report(#""rating":{"grade":"Z"}"#).finishLoop, "unknown grade is not shown")
        XCTAssertNil(try report(#""nextRoute":{"topicId":3,"price":0}"#).finishLoop, "free or unpriced routes are not recommended")
        XCTAssertNil(try report(#""score":{"state":"NOT_SCORED"}"#).finishLoop)
    }

    func testEndCountdownOnlyInTheLastTwoHours() throws {
        let now = try XCTUnwrap(PlayEndCountdown.date("2026-12-22 17:00:00"))
        XCTAssertEqual(PlayEndCountdown.phase(until: now.addingTimeInterval(30 * 60 + 1), inGrace: false, now: now), .endsIn(minutes: 31))
        XCTAssertEqual(PlayEndCountdown.phase(until: now.addingTimeInterval(90 * 60), inGrace: true, now: now), .graceLeft(minutes: 90))
        XCTAssertNil(PlayEndCountdown.phase(until: now.addingTimeInterval(3 * 3600), inGrace: false, now: now))
        XCTAssertNil(PlayEndCountdown.phase(until: now.addingTimeInterval(-1), inGrace: false, now: now))
        XCTAssertNil(PlayEndCountdown.phase(until: nil, inGrace: false, now: now))
    }

    func testNodesResultKeepsPlayUntilVerbatimAndOldServersStayNil() throws {
        let with = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"{"nodes":[],"playUntil":"2026-12-22 20:00:00","playUntilInGrace":true}"#.utf8))
        XCTAssertEqual(with.playUntil, "2026-12-22 20:00:00")
        XCTAssertEqual(with.playUntilInGrace, true)
        let old = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"{"nodes":[]}"#.utf8))
        XCTAssertNil(old.playUntil)
        XCTAssertNil(old.playUntilInGrace)
    }
}
