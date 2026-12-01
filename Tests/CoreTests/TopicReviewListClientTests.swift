import XCTest
@testable import QuestifyCore

/// MP wave2 查看全部 N 条评价 (`api/comment/list`, owner_type 1, pageSize 50).
final class TopicReviewListClientTests: XCTestCase {
    func testFieldsAndDecodeRowsOrArray() {
        XCTAssertEqual(TopicReviewListClient.fields(topicID: 9), ["owner_type": "1", "owner_id": "9", "pageNum": "1", "pageSize": "50"])
        let rows = TopicReviewListClient.decode(Data(#"{"code":200,"data":{"rows":[{"id":1,"contents":"[剧透]好","imgList":["/a.png"]},{"id":2,"contents":"不错"}]}}"#.utf8))
        guard case .loaded(let list) = rows else { return XCTFail("rows") }
        XCTAssertEqual(list.map(\.id), [1, 2]); XCTAssertTrue(list[0].isSpoiler); XCTAssertEqual(list[0].photos, ["/a.png"])
        guard case .loaded(let bare) = TopicReviewListClient.decode(Data(#"{"code":200,"data":[{"id":3,"contents":"x","imgArr":"/b.png; /c.png"}]}"#.utf8)) else { return XCTFail("array") }
        XCTAssertEqual(bare.first?.photos, ["/b.png", "/c.png"])
        XCTAssertEqual(TopicReviewListClient.decode(Data(#"{"code":500,"msg":"x"}"#.utf8)), .unavailable)
        XCTAssertEqual(TopicReviewListClient.decode(Data(#"{"code":200,"data":{"rows":"bad"}}"#.utf8)), .unavailable)
    }
}
