import XCTest
@testable import QuestifyCore

/// r17 L12 finish result and D8 play-until time. Synthetic payloads shaped like `PlayerRunReportVO` and `/api/play/nodes`.
final class PostGameFinishLoopTests: XCTestCase {
    private func report(_ extra: String, runState: String = "COMPLETED") throws -> PostGameRunReport {
        try XCTUnwrap(PostGameRunReport.decode(Data(#"{"topicId":9,"runState":"\#(runState)","scopeKind":"RUN","completionKind":"LEGITIMATE_COMPLETION",\#(extra)}"#.utf8)))
    }

    func testCompletedRunReadsRatingGridAndGallery() throws {
        let loop = try XCTUnwrap(report(#"""
        "rating":{"grade":"A","percent":76},
        "shareGrid":{"cells":["PERFECT","HINTED","REVEALED","SKIPPED","DONE","BOGUS"],"text":"城瘾 · 路线","rewarded":false},
        "endingGallery":{"items":[{"id":"good","achieved":true,"title":"好结局","sharePercent":25},{"id":"bad","achieved":false,"title":"剧透","sharePercent":75}],"sampleShown":true},
        "nextRoute":{"topicId":105,"title":"下一条","price":29}
        """#).finishLoop)
        XCTAssertEqual(loop.rating, .init(grade: "A", percent: 76))
        XCTAssertEqual(loop.grid?.cells, [.perfect, .hinted, .revealed, .skipped, .done])
        XCTAssertEqual(loop.grid?.text, "城瘾 · 路线")
        XCTAssertEqual(loop.gallery?.achieved, 1)
        XCTAssertEqual(loop.gallery?.items[0].title, "好结局")
        XCTAssertNil(loop.gallery?.items[1].title, "an ending not reached has no title, whatever the server sent")
        XCTAssertEqual(loop.gallery?.items[1].sharePercent, 75)
    }

    func testAPaidNextRouteAloneIsNotAFinishResult() throws {
        XCTAssertNil(try report(#""nextRoute":{"topicId":105,"title":"下一条","price":29}"#).finishLoop)
    }

    func testSharesHiddenBelowSampleAndSingleEndingHasNoGallery() throws {
        let hidden = try report(#""endingGallery":{"items":[{"id":"a","achieved":true,"title":"A","sharePercent":40},{"id":"b","achieved":false}],"sampleShown":false}"#)
        XCTAssertNil(hidden.finishLoop?.gallery?.items[0].sharePercent)
        XCTAssertNil(try report(#""endingGallery":{"items":[{"id":"a","achieved":true}],"sampleShown":true}"#).finishLoop)
    }

    func testUnfinishedUnknownAndOlderReportsCarryNothing() throws {
        XCTAssertNil(try report(#""rating":{"grade":"S","percent":99}"#, runState: "IN_PROGRESS").finishLoop)
        XCTAssertNil(try report(#""rating":{"grade":"Z"}"#).finishLoop, "an unknown grade is not shown")
        XCTAssertNil(try report(#""score":{"state":"NOT_SCORED"}"#).finishLoop)
    }

    func testPlayUntilIsReadForActivitiesOnly() throws {
        func nodes(_ extra: String) throws -> PlayNodesResult {
            try JSONDecoder().decode(PlayNodesResult.self, from: Data((#"{"nodes":[]"# + extra + "}").utf8))
        }
        let run = try nodes(#","playUntil":"2026-12-22 20:00:00","playUntilInGrace":true"#)
        XCTAssertEqual(run.playUntilDate, PostGameJSON.date("2026-12-22 20:00:00")); XCTAssertNotNil(run.playUntilDate)
        XCTAssertEqual(run.playUntilInGrace, true)
        XCTAssertNil(try nodes(#","selfPlay":true,"playUntil":"2026-12-22 20:00:00""#).playUntilDate)
        let old = try nodes("")
        XCTAssertNil(old.playUntilDate); XCTAssertNil(old.playUntilInGrace)
    }
}
