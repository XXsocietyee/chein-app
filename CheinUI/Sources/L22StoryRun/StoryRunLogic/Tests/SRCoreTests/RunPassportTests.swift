import XCTest
@testable import SRCore
import SRSamples

final class RunPassportTests: XCTestCase {
    func testCompletedBookMatchesMiniProgram() throws {
        let run = Samples.run("圆满")
        let book = try XCTUnwrap(RunPassport(run, sessionID: run.sessionId, ending: "甲\n乙"))
        XCTAssertEqual(book.dice, [15, 16, 23])
        XCTAssertEqual(book.date, "2026.12.23")
        XCTAssertEqual(book.ending, "甲。乙")
        XCTAssertEqual(RunPassport.place("1 · 甲"), "甲")
        XCTAssertEqual(book.said, run.echo.last(where: { $0.stop != 0 })?.text)
        XCTAssertNil(RunPassport(run, sessionID: "other", ending: ""))
        XCTAssertNil(RunPassport(Samples.run("走故事"), sessionID: nil, ending: ""))
        XCTAssertNil(RunPassport(nil, sessionID: nil, ending: ""))
    }

    func testEndingStopsAtSentenceOrEllipsis() {
        let long = String(repeating: "甲", count: 61)
        XCTAssertEqual(RunPassport.whole("甲！」\n" + long), "甲！」")
        XCTAssertEqual(RunPassport.whole(long), String(long.prefix(59)) + "…")
        XCTAssertEqual(RunPassport.whole("甲，\n乙"), "甲，乙")
    }
}
