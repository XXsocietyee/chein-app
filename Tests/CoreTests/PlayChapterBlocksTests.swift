import XCTest
@testable import QuestifyCore

/// 章节正文的块：和章节在同一份回应里，坏的一块不拖垮整章。
final class PlayChapterBlocksTests: XCTestCase {
    private func chapter(_ blocks: String) throws -> PlayChapter {
        try JSONDecoder().decode(PlayChapter.self, from: Data(#"{"chapterId":7,"name":"最后一夜","description":"今晚是最后一夜。"\#(blocks)}"#.utf8))
    }

    func testBlocksKeepTheAuthorsOrder() throws {
        let read = try chapter(#","blocks":[{"type":"text","key":"a","content":"今晚是最后一夜。"},{"type":"node","key":"n","nodeId":"11"},{"type":"image","url":"https://example.com/a.jpg","altText":"旧签"},{"type":"gallery","images":[{"url":"https://example.com/b.jpg"},{"url":"https://example.com/c.jpg","line":"它一直在响"}]},{"type":"cap","cap":"end","content":"说完了。"}]"#).blocks
        XCTAssertEqual(read.map(\.type), ["text", "node", "image", "gallery", "cap"])
        XCTAssertEqual(read[0].key, "a"); XCTAssertEqual(read[1].nodeID, 11); XCTAssertEqual(read[2].url, "https://example.com/a.jpg"); XCTAssertEqual(read[2].altText, "旧签")
        XCTAssertEqual(read[3].pictures.map(\.line), [nil, "它一直在响"]); XCTAssertEqual(read[4].cap, "end")
    }

    func testMissingOrBrokenBlocksLeaveTheChapterReadable() throws {
        for raw in ["", #","blocks":null"#, #","blocks":"坏的""#, #","blocks":[3]"#] {
            let read = try chapter(raw)
            XCTAssertEqual(read.blocks, [], raw); XCTAssertEqual(read.description, "今晚是最后一夜。", raw)
        }
        let one = try chapter(#","blocks":[{"type":"node","nodeId":{"x":1}},{"type":"text","content":5},{"content":"没写是哪种"}]"#).blocks
        XCTAssertEqual(one.map(\.type), ["node", "text", ""]); XCTAssertNil(one[0].nodeID); XCTAssertNil(one[1].content)
    }
}
