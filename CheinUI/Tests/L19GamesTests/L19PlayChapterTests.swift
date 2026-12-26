import CheinDesign
import Foundation
import Testing
@testable import L19Games

/// ui-1 play-chapter: what the chapter page and 章节 show, from the server's chapter fields only.
@Suite struct L19PlayChapterTests {
    private func chapter(_ id: Int, number: Int? = nil, title: String? = "章", text: String? = "第一段\n\n第二段",
                         picture: String? = "https://example.com/c.jpg", audio: String? = nil, open: Bool = true) -> L19PlayChapter {
        L19PlayChapter(id: id, number: number ?? id, title: title, text: text, pictureURL: picture,
                       narration: L19ChapterNarration(id: id, title: title ?? "", rawURL: audio), open: open)
    }

    @Test func listedKeepsLockedAndOpenWithContent() {
        let read = chapter(1)
        let empty = chapter(2, title: nil, text: "  ", picture: nil)
        let lockedNamed = chapter(3, title: "窗边的另一只", open: false)
        let lockedUnnamed = chapter(4, title: nil, text: nil, picture: nil, open: false)
        let listed = L19PlayChapter.listed([read, empty, lockedNamed, lockedUnnamed])
        #expect(listed.map(\.id) == [1, 3, 4])
    }

    @Test func lockedChapterKeepsOnlyNumberAndSentTitle() {
        let locked = chapter(3, title: " 窗边的另一只 ", audio: "https://example.com/3.m4a", open: false)
        #expect(locked.title == "窗边的另一只")
        #expect(locked.paragraphs.isEmpty)
        #expect(locked.pictureURL == nil)
        #expect(locked.narration == nil)
        let unnamed = chapter(4, title: "   ", open: false)
        #expect(unnamed.title == nil)
    }

    @Test func noPictureMeansNoPicture() {
        #expect(chapter(1, picture: nil).pictureURL == nil)
        #expect(chapter(1, picture: "http://example.com/c.jpg").pictureURL == nil)
        #expect(chapter(1, picture: "   ").pictureURL == nil)
        #expect(chapter(1).pictureURL?.absoluteString == "https://example.com/c.jpg")
    }

    @Test func noTextMeansNoParagraphs() {
        #expect(chapter(1, text: nil).paragraphs.isEmpty)
        #expect(chapter(1, text: " \n \n").paragraphs.isEmpty)
        #expect(chapter(1, text: "  一 \r\n\n 二\n").paragraphs == ["一", "二"])
        // A chapter with only a title is still listed; with nothing at all it is not.
        #expect(chapter(1, text: nil, picture: nil).hasContent)
        #expect(!chapter(1, title: nil, text: nil, picture: nil).hasContent)
        #expect(chapter(1, title: nil, text: nil, picture: nil, audio: "https://example.com/1.m4a").hasContent)
    }

    // games-w5: the author's mark of a handwritten note is never shown; a line with only the mark is dropped.
    @Test func theNoteMarkIsNotShown() {
        #expect(L19PlayChapter.paragraphs("一\n[手写]\n[手写] 信\n[手写]\u{3000}笺") == ["一", "信", "笺"])
        #expect(L19PlayChapter.paragraphs("信里的[手写]") == ["信里的[手写]"])
    }

    // Owner review on #769, point 4.
    @Test func unlockWaitsWhileThePageIsBusy() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2, open: false)])
        unlocks.read([chapter(1), chapter(2)])
        #expect(unlocks.waiting == 2)
        // A sheet, the camera, the answer field or narration: nothing opens, the chapter keeps waiting.
        #expect(unlocks.take(pageFree: false) == nil)
        #expect(unlocks.waiting == 2)
        // Back on the free play page: it opens once.
        #expect(unlocks.take(pageFree: true) == 2)
        #expect(unlocks.take(pageFree: true) == nil)
        // The next read with the same chapters opens nothing again.
        unlocks.read([chapter(1), chapter(2)])
        #expect(unlocks.waiting == nil)
    }

    // Owner review on #771 (6b27dcace): a waiting chapter opened by hand from 章节 does not open again after Close.
    @Test func waitingChapterOpenedFromListDoesNotOpenAgain() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2, open: false), chapter(3, open: false)])
        unlocks.read([chapter(1), chapter(2), chapter(3, open: false)])
        #expect(unlocks.waiting == 2)
        unlocks.opened(2)
        #expect(unlocks.waiting == nil)
        #expect(unlocks.take(pageFree: true) == nil)
        // Opening another chapter by hand leaves the waiting one alone.
        unlocks.read([chapter(1), chapter(2), chapter(3)])
        unlocks.opened(1)
        #expect(unlocks.take(pageFree: true) == 3)
    }

    @Test func twoUnlocksAtOnceOpenOnlyTheNewest() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2, open: false), chapter(3, open: false)])
        unlocks.read([chapter(1), chapter(2), chapter(3)])
        #expect(unlocks.take(pageFree: true) == 3)
        #expect(unlocks.take(pageFree: true) == nil)
        // One after the other while the page is busy: still only the newest waits.
        var busy = L19ChapterUnlocks()
        busy.read([chapter(1), chapter(2, open: false), chapter(3, open: false)])
        busy.read([chapter(1), chapter(2), chapter(3, open: false)])
        busy.read([chapter(1), chapter(2), chapter(3)])
        #expect(busy.take(pageFree: true) == 3)
    }

    @Test func resumedRunOpensNothingAlreadyOpen() {
        // Launch, relaunch or a resumed run: the first read only learns what is open.
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2), chapter(3, open: false)])
        #expect(unlocks.waiting == nil)
        #expect(unlocks.take(pageFree: true) == nil)
        // After a reset (another account or version) the same holds.
        unlocks.reset()
        unlocks.read([chapter(1), chapter(2), chapter(3)])
        #expect(unlocks.take(pageFree: true) == nil)
    }

    @Test func unlockSkipsChaptersWithNothingToShowAndRelocked() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2, open: false)])
        unlocks.read([chapter(1), chapter(2, title: nil, text: nil, picture: nil)])
        #expect(unlocks.waiting == nil)
        var relocked = L19ChapterUnlocks()
        relocked.read([chapter(1), chapter(2, open: false)])
        relocked.read([chapter(1), chapter(2)])
        relocked.read([chapter(1), chapter(2, open: false)])
        #expect(relocked.take(pageFree: true) == nil)
    }

    // Owner review on #771, point 1: an unlock never covers what the player is doing, and never swaps a chapter page.
    @Test func gateIsFreeOnlyOnAnUncoveredRunPage() {
        #expect(L19ChapterGate(page: .run, inFront: true).free)
        #expect(!L19ChapterGate(page: .run, inFront: false).free)
        // Station sheet: camera, answer field, code entry.
        #expect(!L19ChapterGate(page: .run, inFront: true, stationSheet: true).free)
        // Reading chapter 1: chapter 2 waits until Close.
        #expect(!L19ChapterGate(page: .run, inFront: true, chapterOpen: true).free)
        // Team panel, menu, dialog or a pushed page.
        #expect(!L19ChapterGate(page: .run, inFront: true, otherCover: true).free)
        #expect(!L19ChapterGate(page: .run, inFront: true, narrating: true).free)
        // Loading, error, recovery, ended: nothing opens.
        #expect(!L19ChapterGate(page: .other, inFront: true).free)
    }

    @Test func unlockDuringAnOpenChapterWaitsForClose() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2, open: false)])
        unlocks.read([chapter(1), chapter(2)])
        let reading = L19ChapterGate(page: .run, inFront: true, chapterOpen: true)
        #expect(unlocks.take(pageFree: reading.free) == nil)
        let closed = L19ChapterGate(page: .run, inFront: true)
        #expect(unlocks.take(pageFree: closed.free) == 2)
    }

    // Owner review on #771, point 3: the last stop completes the run and opens the ending in the same read.
    @Test func endingOpensOnceOverTheFinishedPage() {
        var unlocks = L19ChapterUnlocks()
        unlocks.read([chapter(1), chapter(2), chapter(3, open: false)])
        // The completing read (counted although the run is no longer active).
        unlocks.read([chapter(1), chapter(2), chapter(3)])
        let finished = L19ChapterGate(page: .finished, inFront: true)
        #expect(finished.free)
        #expect(unlocks.take(pageFree: finished.free) == 3)
        #expect(unlocks.take(pageFree: finished.free) == nil)
        // Reopening the finished run later (a new session's first read) does not open it again.
        var later = L19ChapterUnlocks()
        later.read([chapter(1), chapter(2), chapter(3)])
        #expect(later.take(pageFree: finished.free) == nil)
    }

    @Test func readCarriesChaptersAndDefaultsToNone() {
        let plain = L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: .active,
                                stations: [], doneCount: 0, activityID: nil)
        #expect(plain.chapters.isEmpty)
        let read = L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: .active,
                               stations: [], doneCount: 0, activityID: nil, chapters: [chapter(1)])
        #expect(read.chapters.map(\.id) == [1])
    }

    @Test func chapterMark() {
        #expect(L19ChapterCopy.mark(2, lang: .zh) == "第二章")
        #expect(L19ChapterCopy.mark(10, lang: .zh) == "第十章")
        #expect(L19ChapterCopy.mark(12, lang: .zh) == "第 12 章")
        #expect(L19ChapterCopy.mark(2, lang: .en) == "Chapter 2")
    }
}
