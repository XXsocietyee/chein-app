import XCTest
@testable import QuestifyCore

/// G5-journey: wave2 settle (MP subpackageJourney/pages/settle/index.js `_reviewText`, journey-view.js reportView
/// medal / quote fields, share-card.js `cardLines`).
final class G5JourneySettleTests: XCTestCase {
    private func data(_ json: String) -> Data { Data(json.utf8) }

    func testReportReadsFinishMedalAndEndingQuoteWithAliases() throws {
        let finish = try XCTUnwrap(PostGameRunReport.decode(data(#"""
        {"runState":"COMPLETED","scopeKind":"RUN","finishMedalImg":"https://cdn.example.com/m.png","finishMedalName":" 夜巡者 ","endingQuote":"  城市\n 记得  你  "}
        """#)))
        XCTAssertEqual(finish.finishMedalImg, "https://cdn.example.com/m.png")
        XCTAssertEqual(finish.finishMedalName, "夜巡者")
        XCTAssertEqual(finish.shareQuote, "城市 记得 你")
        let alias = try XCTUnwrap(PostGameRunReport.decode(data(#"""
        {"runState":"COMPLETED","medalImg":"https://cdn.example.com/a.png","finishMedalImg":"https://cdn.example.com/b.png","medalName":"甲","finishMedalName":"乙","quote":"q"}
        """#)))
        XCTAssertEqual(alias.finishMedalImg, "https://cdn.example.com/a.png", "medalImg wins over finishMedalImg")
        XCTAssertEqual(alias.finishMedalName, "甲")
        XCTAssertEqual(alias.endingQuote, "q")
        let none = try XCTUnwrap(PostGameRunReport.decode(data(#"{"runState":"IN_PROGRESS","medalImg":"/rel/x.png","endingQuote":null}"#)))
        XCTAssertNil(none.finishMedalImg, "a relative path is not drawn")
        XCTAssertNil(none.endingQuote)
    }

    func testShareCapsMedalAndQuote() {
        XCTAssertEqual(PostGameRunReport.shareQuote(String(repeating: "字", count: 60))?.count, 44)
        XCTAssertNil(PostGameRunReport.shareQuote("   \n "))
    }

    func testStarFillsOnlyUnratedDimensions() {
        var review = JourneySettleReview()
        review.pickDim(.play, 2)
        review.pickStar(4)
        XCTAssertEqual(review.stars, 4)
        XCTAssertEqual(review.value(.story), 4)
        XCTAssertEqual(review.value(.play), 2, "a rated dimension keeps its value")
        XCTAssertEqual(review.value(.route), 4)
        review.pickStar(1)
        XCTAssertEqual(review.value(.story), 4, "already filled")
        review.pickDim(.route, 0)
        XCTAssertEqual(review.value(.route), 4, "0 is ignored")
    }

    func testContentsEncodeSpoilerAndDimsBeforeTheBody() {
        var review = JourneySettleReview()
        XCTAssertEqual(review.contents(tags: [], text: "  "), "", "no body, nothing to send")
        XCTAssertEqual(review.contents(tags: ["故事好"], text: "好玩"), "故事好。好玩", "no dims: no token")
        review.pickDim(.story, 5)
        review.pickDim(.play, 3)
        XCTAssertEqual(review.contents(tags: [], text: "x"), "x", "only when all three are above 0")
        review.pickDim(.route, 4)
        review.spoiler = true
        XCTAssertEqual(review.contents(tags: ["故事好", "路太远"], text: " 结局反转 "), "[剧透] [氛围5/玩法3/实景4] 故事好，路太远。结局反转")
        XCTAssertEqual(review.contents(tags: [], text: String(repeating: "a", count: 600)).count, 500)
    }

    /// content-render 9d: node `medalStyle` defaults to glow (MP `n.medalStyle || 'glow'`).
    func testNodeMedalStyleDefaultsToGlow() throws {
        func extras(_ json: String) throws -> PlayNodeExtras {
            PlayNodeExtras(raw: try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)))
        }
        XCTAssertEqual(try extras(#"{}"#).medalStyle, "glow")
        XCTAssertEqual(try extras(#"{"medalStyle":""}"#).medalStyle, "glow")
        XCTAssertTrue(try extras(#"{"medalStyle":"enamel"}"#).medalIsEnamel)
    }
}
