import XCTest
@testable import QuestifyCore

/// parity/g1-template: MP shelf/index.js `decorateTopic` / `fmtSec` and art.js card copy.
final class TemplateShelfCardCopyTests: XCTestCase {
    func testDurationMatchesMPFmtSec() {
        XCTAssertNil(TemplateShelfCardCopy.duration(seconds: nil))
        XCTAssertNil(TemplateShelfCardCopy.duration(seconds: 29))
        XCTAssertEqual(TemplateShelfCardCopy.duration(seconds: 1800)?.zh, "30 分钟")
        XCTAssertEqual(TemplateShelfCardCopy.duration(seconds: 3600)?.zh, "1 小时")
        XCTAssertEqual(TemplateShelfCardCopy.duration(seconds: 5400)?.zh, "1 小时30 分")
    }

    func testTopicMetaOrderAndRules() {
        let player = TemplateShelfCardCopy.topicMeta(previewOnly: false, templateStatus: "EXPERIMENTAL", chapterCount: 3,
                                                     gameCount: 5, totalSeconds: 7200, merchantShelf: false)
        XCTAssertEqual(player.zh, "3 章 · 5 个玩法 · 2 小时")
        let merchant = TemplateShelfCardCopy.topicMeta(previewOnly: false, templateStatus: "EXPERIMENTAL", chapterCount: 1,
                                                       gameCount: nil, totalSeconds: nil, merchantShelf: true)
        XCTAssertEqual(merchant.zh, "实验模板")
        let preview = TemplateShelfCardCopy.topicMeta(previewOnly: true, templateStatus: nil, chapterCount: 2,
                                                      gameCount: 0, totalSeconds: 600, merchantShelf: false)
        XCTAssertEqual(preview.zh, "实验预览 · 2 章 · 10 分钟")
    }

    func testTopicTypeAndListFields() throws {
        XCTAssertEqual(TemplateShelfCardCopy.topicType(1).zh, "城市定向")
        XCTAssertEqual(TemplateShelfCardCopy.topicType(2).zh, "自由探索")
        XCTAssertEqual(TemplateShelfCardCopy.topicType(nil).zh, "自由探索")
        let row = try JSONDecoder().decode(DiscoveryTopicTemplate.self, from: Data(
            #"{"id":3,"name":"风味巡游","gameCount":"4","productType":1,"description":"慢慢走"}"#.utf8))
        XCTAssertEqual(row.gameCount, 4)
        XCTAssertEqual(row.productType, 1)
        XCTAssertEqual(row.description, "慢慢走")
        let bare = try JSONDecoder().decode(DiscoveryTopicTemplate.self, from: Data(#"{"id":4,"name":"x"}"#.utf8))
        XCTAssertNil(bare.gameCount); XCTAssertNil(bare.productType); XCTAssertEqual(bare.description, "")
    }

    func testGameCopyTables() {
        XCTAssertEqual(TemplateShelfCardCopy.short("今晚的暗号")?.zh, "说出暗号拿奖励")
        XCTAssertEqual(TemplateShelfCardCopy.group(" 小队竞速点亮 "), .team)
        XCTAssertEqual(TemplateShelfCardCopy.group("今晚的暗号")?.name.zh, "到店互动")
        XCTAssertEqual(TemplateShelfCardCopy.featuredBlurb("一桌任务宾果")?.lead.zh, "三项任务，一桌人。")
        XCTAssertNil(TemplateShelfCardCopy.featuredBlurb("今晚的暗号"))
        XCTAssertNil(TemplateShelfCardCopy.short("G1｜现在出状况，你先选什么"))
    }
}

/// parity/g1-template: MP topic-preview intro.js `guide` falls back to the chapter's first text block.
final class PublicTemplateChapterTextBlockTests: XCTestCase {
    func testTextBlocksKeepOnlyTextContentAndSkipMalformed() throws {
        let json = #"{"id":5,"name":"序","blocks":[{"type":"image","content":"x"},{"type":"text","content":"沿着河走"},7,{"type":"text"}]}"#
        let chapter = try JSONDecoder().decode(PublicTemplateChapter.self, from: Data(json.utf8))
        XCTAssertEqual(chapter.textBlocks, ["沿着河走"])
        let bare = try JSONDecoder().decode(PublicTemplateChapter.self, from: Data(#"{"id":6}"#.utf8))
        XCTAssertEqual(bare.textBlocks, [])
    }
}

/// parity/g1-template: MP market/library shows the server `msg` as the error title.
final class PlatformPassLibraryServerMessageTests: XCTestCase {
    func testServerMessageIsValueTyped() {
        XCTAssertEqual(PlatformPassLibraryServerMessage(message: "主题库维护中"), PlatformPassLibraryServerMessage(message: "主题库维护中"))
    }
}
