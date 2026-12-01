import XCTest
@testable import QuestifyCore

final class TopicReviewsTests: XCTestCase {
    private func decode(_ fields: String = "") throws -> TopicReviews {
        try JSONDecoder().decode(TopicDetail.self, from: Data("{\"id\":17,\"name\":\"Fixture\"\(fields)}".utf8)).reviews
    }

    func testReadsServerScoreAndTotalSeparatelyFromPreview() throws {
        let reviews = try decode(#", "averageRating":4.2,"commentCount":12,"commentList":[{"id":99,"memberId":32,"memberNickname":"Player","createTime":"2030-01-02 10:00","rating":4,"contents":"A good walk."},{"rating":5,"contents":"Another view."}]"#)
        XCTAssertEqual(reviews.averageRating, 4.2)
        XCTAssertEqual(reviews.commentCount, 12)
        XCTAssertEqual(reviews.preview.count, 2)
        XCTAssertEqual(reviews.preview[0].authorName, "Player")
        XCTAssertEqual(reviews.preview[0].createTime, "2030-01-02 10:00")
        XCTAssertEqual(reviews.preview[0].rating, 4)
        XCTAssertEqual(reviews.preview[0].contents, "A good walk.")
        XCTAssertFalse(reviews.hasConfirmedNoReviews)
    }

    func testMissingAndNullMetadataStayUnknown() throws {
        for fields in ["", #", "averageRating":null,"commentCount":null,"commentList":null"#] {
            let reviews = try decode(fields)
            XCTAssertNil(reviews.averageRating)
            XCTAssertNil(reviews.commentCount)
            XCTAssertTrue(reviews.preview.isEmpty)
            XCTAssertFalse(reviews.hasConfirmedNoReviews)
        }
        let reviews = try decode(#", "commentList":[{"rating":5}]"#)
        XCTAssertNil(reviews.commentCount, "A preview never establishes a total")
        XCTAssertNil(reviews.averageRating, "A preview never establishes the server average")
    }

    func testKnownZeroIsDistinctFromAnUnavailablePreview() throws {
        let empty = try decode(#", "averageRating":0,"commentCount":0"#)
        XCTAssertEqual(empty.averageRating, 0)
        XCTAssertEqual(empty.commentCount, 0)
        XCTAssertTrue(empty.hasConfirmedNoReviews)
        XCTAssertFalse(try decode(#", "commentCount":7,"commentList":[]"#).hasConfirmedNoReviews)
        XCTAssertFalse(try decode(#", "commentCount":0,"commentList":[{"contents":"Present row"}]"#).hasConfirmedNoReviews)
    }

    func testRatingsAndCountsAreValidatedWithoutCoercionOrClamping() throws {
        for raw in ["0", "2.5", "5"] {
            XCTAssertNotNil(try decode(",\"averageRating\":\(raw)").averageRating)
        }
        for raw in ["-1", "5.1", "true", "\"4\"", "{}", "[]"] {
            XCTAssertNil(try decode(",\"averageRating\":\(raw)").averageRating)
        }
        for raw in ["0", "12"] {
            XCTAssertNotNil(try decode(",\"commentCount\":\(raw)").commentCount)
        }
        for raw in ["-1", "1.5", "true", "\"12\"", "{}", "[]"] {
            XCTAssertNil(try decode(",\"commentCount\":\(raw)").commentCount)
        }
        for raw in ["1", "5"] {
            XCTAssertNotNil(try decode(",\"commentList\":[{\"rating\":\(raw)}]").preview[0].rating)
        }
        for raw in ["null", "0", "-1", "6", "3.5", "true", "\"4\"", "{}", "[]"] {
            XCTAssertNil(try decode(",\"commentList\":[{\"rating\":\(raw)}]").preview[0].rating)
        }
    }

    func testMalformedListsAndRowsCannotBecomeEmptySuccess() {
        for raw in ["{}", "true", "1", "\"bad\"", "[null]", "[1]", "[[]]"] {
            XCTAssertThrowsError(try decode(",\"commentList\":\(raw)"))
        }
        for key in ["memberNickname", "createTime", "contents"] {
            XCTAssertThrowsError(try decode(",\"commentList\":[{\"\(key)\":42}]"))
        }
    }

    func testPreviewIsBoundedToFiveRowsWithoutDeduplicatingUnnamedReviews() throws {
        let row = #"{"contents":"Same text"}"#
        let five = Array(repeating: row, count: 5).joined(separator: ",")
        XCTAssertEqual(try decode(",\"commentList\":[\(five)]").preview.count, 5)
        XCTAssertThrowsError(try decode(",\"commentList\":[\(five),\(row)]"))
    }

    func testBlankDisplayFieldsStayUnavailableAndRealTextIsPreserved() throws {
        let review = try decode(#", "commentList":[{"memberNickname":"  ","createTime":"\n","contents":""},{"contents":"  **literal**\nSecond line  "}]"#).preview
        XCTAssertNil(review[0].authorName)
        XCTAssertNil(review[0].createTime)
        XCTAssertNil(review[0].contents)
        XCTAssertNil(review[0].rating)
        XCTAssertEqual(review[1].contents, "  **literal**\nSecond line  ")
    }

    func testReviewsCannotProvideStoryUnlockOrPublisherAuthority() throws {
        let raw = #"{"id":7,"name":"Locked route","storyLocked":true,"totalChapterCount":4,"unlockedChapterCount":1,"chaptersList":[{"id":11,"title":"Visible teaser","nodes":[]}],"commentCount":100,"averageRating":5,"commentList":[{"rating":5,"contents":"Public review","isOwner":true,"isSignUp":1,"memberId":42,"token":"ignored","phone":"ignored","answer":"hidden","chaptersList":[{"id":99,"nodes":[{"id":88}]}]}]}"#
        let detail = try JSONDecoder().decode(TopicDetail.self, from: Data(raw.utf8))
        XCTAssertTrue(detail.showStoryPaywall)
        XCTAssertEqual(detail.lockedChapterCount, 3)
        XCTAssertEqual(detail.chapters.map(\.id), [11])
        XCTAssertTrue(detail.chapters[0].nodes.isEmpty)
        XCTAssertFalse(detail.isSignUp)
        XCTAssertFalse(detail.isOwner)
        XCTAssertEqual(detail.reviews.preview[0].contents, "Public review")
        XCTAssertEqual(Set(Mirror(reflecting: detail.reviews.preview[0]).children.compactMap(\.label)),
                       Set(["id", "authorName", "createTime", "rating", "contents", "displayText", "isSpoiler", "verified", "dimensions", "tags", "photos"]))
    }

    /// MP wave2 pages/topic/utils/review-view.js decorateComment.
    func testWave2ReviewMarkersAreStrippedAndSpoilerFolded() throws {
        let reviews = try decode(#", "commentList":[{"contents":"[剧透][氛围5/玩法4/实景3]【标签：烧脑，适合夜游】结局反转很好"},{"contents":"[剧透]raw","displayContent":"服务端正文","spoiler":true,"verifiedPlayer":true,"dimensions":{"氛围":5,"玩法":0},"tags":["治愈"]},{"contents":"普通评价"}]"#)
        let inline = reviews.preview[0]
        XCTAssertEqual(inline.displayText, "结局反转很好")
        XCTAssertTrue(inline.isSpoiler)
        XCTAssertEqual(inline.dimensions, ["氛围 5", "玩法 4", "实景 3"])
        XCTAssertEqual(inline.tags, ["烧脑", "适合夜游"])
        XCTAssertFalse(inline.verified)
        let server = reviews.preview[1]
        XCTAssertEqual(server.displayText, "服务端正文")
        XCTAssertTrue(server.isSpoiler)
        XCTAssertTrue(server.verified)
        XCTAssertEqual(server.dimensions, ["氛围 5"])
        XCTAssertEqual(server.tags, ["治愈"])
        XCTAssertFalse(reviews.preview[2].isSpoiler)
        XCTAssertEqual(reviews.preview[2].displayText, "普通评价")
    }

    /// MP wave2 buildRatingBars + per-review report id.
    func testRatingBarsAndReviewID() throws {
        let reviews = try decode(#", "commentCount":10,"ratingDistribution":{"5":6,"4":2,"1":1,"9":3},"commentList":[{"id":"77","contents":"好"}]"#)
        XCTAssertEqual(reviews.ratingBars.map(\.star), [5, 4, 3, 2, 1])
        XCTAssertEqual(reviews.ratingBars.map(\.count), [6, 2, 0, 0, 1])
        XCTAssertEqual(reviews.ratingBars.map(\.percent), [60, 20, 0, 0, 10])
        XCTAssertEqual(reviews.preview.first?.id, 77)
        XCTAssertTrue(try decode(#", "commentList":[]"#).ratingBars.isEmpty)
    }
}
