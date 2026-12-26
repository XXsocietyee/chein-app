import CheinDesign
import Testing
@testable import L19Games

@Suite @MainActor
struct L19TeamNoticeTests {
    private func line(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }

    @Test func linesWaitInOrderAndOnlyOnce() {
        let board = L19TeamBoard()
        board.post(line("a"))
        board.post(line("b"))
        board.post(line("a"))
        #expect(board.waiting == [line("a"), line("b")])
        board.said(line("b"))
        #expect(board.waiting.first == line("a"))
        board.said(line("a"))
        #expect(board.waiting == [line("b")])
    }

    @Test func oldNewsMakesRoomAndLeavingClears() {
        let board = L19TeamBoard()
        for text in ["a", "b", "c", "d"] { board.post(line(text)) }
        #expect(board.waiting == [line("b"), line("c"), line("d")])
        board.clear()
        #expect(board.waiting.isEmpty)
    }
}
