import CheinDesign
import Testing
@testable import L17Topics

/// 我的项目 / 项目主页 live writes: only the server's "done" reads as success; a refused or lost answer shows the
/// server's sentence or a plain failure (the page then reads its list again).
@Suite struct ProjectWriteTests {
    private let done = CheinCopy(zh: "已下架，可随时重新上架", en: "Unlisted; you can relist anytime")

    @Test func doneIsTheOnlySuccess() {
        #expect(L17ProjWrite.message(.done, done: done) == done)
        #expect(L17ProjWrite.doneCopy("confirm-off-") == done)
    }

    @Test func aLostAnswerIsNoSuccess() {
        let lost: CheinCopy = L17ProjWrite.message(.failed(message: ""), done: done)
        #expect(lost != done)
        #expect(lost.zh == "操作失败，请重试")
        #expect(L17ProjWrite.message(.unavailable, done: done) != done)
    }

    @Test func aRefusalShowsTheServerSentence() {
        let refused: CheinCopy = L17ProjWrite.message(.failed(message: " 状态已变更，请刷新 "), done: done)
        #expect(refused.zh == "状态已变更，请刷新")
    }
}
