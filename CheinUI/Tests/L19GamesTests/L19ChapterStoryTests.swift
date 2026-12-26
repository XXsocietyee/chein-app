import CheinDesign
import Foundation
import Testing
@testable import L19Games

// games-w6: the authored story on the chapter page, the chapters to read again after a run, and each stop's result.

@Suite struct L19ChapterStoryTests {
    private func chapter(_ id: Int, title: String? = "章", text: String? = "简介", open: Bool = true, story: [L19ChapterPiece] = []) -> L19PlayChapter {
        L19PlayChapter(id: id, number: id, title: title, text: text, pictureURL: nil, narration: nil, open: open, story: story)
    }

    @Test func theStoryComesBeforeTheIntroduction() {
        let story: [L19ChapterPiece] = [.text("第一段", speaker: nil), .divider, .text("第二段", speaker: "店主")]
        let told = chapter(1, story: story)
        #expect(told.pieces == story)
        #expect(told.paragraphs == ["简介"])
        #expect(told.hasMoreToRead)
    }

    @Test func withoutAStoryTheTextIsShown() {
        let plain = chapter(1, text: "一\n二")
        #expect(plain.pieces == [.text("一", speaker: nil), .text("二", speaker: nil)])
        #expect(!plain.hasMoreToRead)
        // The same words twice are nothing more to read.
        #expect(!chapter(1, text: "一", story: [.text("一", speaker: nil)]).hasMoreToRead)
    }

    @Test func aLockedChapterHasNoStory() {
        let locked = chapter(2, open: false, story: [.text("剧透", speaker: nil)])
        #expect(locked.story.isEmpty)
        #expect(locked.pieces.isEmpty)
        #expect(!locked.hasMoreToRead)
    }

    @Test func aStoryAloneIsContent() {
        let told = chapter(1, title: nil, text: nil, story: [.text("一", speaker: nil)])
        #expect(told.hasContent)
        #expect(L19PlayChapter.listed([told]).count == 1)
    }

    @Test func storyPicturesAreHttpsOnly() {
        #expect(L19ChapterPiece.remotePicture("http://example.com/a.jpg", label: nil) == nil)
        #expect(L19ChapterPiece.remotePicture(nil, label: nil) == nil)
        let picture = L19ChapterPiece.remotePicture("https://example.com/a.jpg", label: "  ")
        #expect(picture == URL(string: "https://example.com/a.jpg").map { L19ChapterPiece.picture($0, label: nil) })
    }

    @Test func afterTheRunOnlyReadableChaptersStand() {
        let rows = [chapter(1), chapter(2, open: false), chapter(3, text: nil), chapter(4, text: nil, story: [.text("一", speaker: nil)])]
        #expect(L19FinishRecordView.readable(rows).map(\.id) == [1, 4])
    }

    @Test func aStopSaysOnlyWhatTheServerSent() {
        #expect(L19FinishStamp(id: "1", name: "a", way: .solved, score: 70).result(.zh) == "解开 · 70/100")
        #expect(L19FinishStamp(id: "1", name: "a", way: .skipped, score: nil).result(.zh) == "跳过")
        #expect(L19FinishStamp(id: "1", name: "a", way: .revealed, score: 0).result(.en) == "Answer shown · 0/100")
        #expect(L19FinishStamp(id: "1", name: "a", way: nil, score: nil).result(.zh).isEmpty)
    }
}
