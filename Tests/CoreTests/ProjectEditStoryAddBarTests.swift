import XCTest
@testable import QuestifyCore

/// parity/g1-template: MP fabu 「添加」 bar order, cast-gated 对白, speakers and image-group layouts.
final class ProjectEditStoryAddBarTests: XCTestCase {
    func testBarOrderMatchesMPAndDialogueFollowsParagraphOnlyWhenCastIsOn() {
        XCTAssertEqual(ProjectEditStoryAddBar.items(castOn: false), [.text, .gallery, .audio, .play, .branch, .divider])
        XCTAssertEqual(ProjectEditStoryAddBar.items(castOn: true), [.text, .line, .gallery, .audio, .play, .branch, .divider])
    }

    func testCastSwitchAndSpeakers() {
        var draft = ProjectEditDraft()
        XCTAssertFalse(ProjectEditStoryAddBar.castOn(draft))
        XCTAssertEqual(ProjectEditStoryAddBar.speakers(draft).map(\.zh), ["旁白", "玩家"])
        draft.preserved["castConfig"] = .object(["enabled": .bool(true), "cast": .array([
            .object(["id": .string("c1"), "name": .string("老周")]), .object(["id": .string("c2"), "name": .string(" ")])])])
        XCTAssertTrue(ProjectEditStoryAddBar.castOn(draft))
        XCTAssertEqual(ProjectEditStoryAddBar.speakers(draft).map(\.zh), ["老周", "未命名角色", "旁白", "玩家"])
        XCTAssertTrue(ProjectEditStoryAddBar.speakers(draft)[2].isNarrator)
        draft.preserved["castConfig"] = .string(#"{"enabled":false,"cast":[]}"#)
        XCTAssertFalse(ProjectEditStoryAddBar.castOn(draft))
    }

    func testGalleryAndLineBlocks() {
        let gallery = ProjectEditStoryAddBar.galleryBlock(layout: 3)
        XCTAssertEqual(gallery.kind, .gallery)
        XCTAssertEqual(gallery.sourceFields?["layout"], .number(3))
        XCTAssertEqual(gallery.sourceFields?["images"], .array([]))
        XCTAssertEqual(ProjectEditStoryAddBar.galleryBlock(layout: 9).sourceFields?["layout"], .number(4))
        XCTAssertEqual(ProjectEditStoryAddBar.galleryLayouts.map(\.zh), ["单图", "双图", "三图", "四图"])
        XCTAssertEqual(ProjectEditStoryBranchPaint.cardQuestion(""), "写一个问题")
        XCTAssertEqual(ProjectEditStoryBranchPaint.cardQuestion("去左边"), "去左边")
        XCTAssertEqual(ProjectEditStoryBranchPaint.previewTitle("  "), "写一个问题")
        let rows = ProjectEditStoryBranchPaint.rows(options: [
            .object(["text": .string(""), "to": .string("continue")]),
            .object(["text": .string("离开"), "to": .string("end")]),
            .object(["text": .string(" "), "to": .string("chapter:2")])
        ], chapterCount: 3, currentIndex: 0)
        XCTAssertEqual(rows.map(\.letter), ["A", "B", "C"])
        XCTAssertEqual(rows.map(\.text), ["选项", "离开", " "])
        XCTAssertEqual(rows.map(\.destination), ["继续本章", "结束本章", "跳到第 2 章"])
        XCTAssertEqual(rows.map(\.preview), ["选项 A", "离开", "选项 C"])
        XCTAssertEqual(ProjectEditStoryBranchPaint.destination("chapter:1", chapterCount: 3, currentIndex: 0), "chapter:1")
        XCTAssertEqual(ProjectEditStoryBranchPaint.destination("side", chapterCount: 3, currentIndex: 0), "side")
        let line = ProjectEditStoryAddBar.lineBlock(speaker: "c1")
        XCTAssertEqual(line.kind, .line)
        XCTAssertEqual(line.sourceFields?["speaker"], .string("c1"))
    }
}
