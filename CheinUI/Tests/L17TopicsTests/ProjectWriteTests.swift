import CheinDesign
import CheinRoute
import Testing
@testable import L17Topics

/// 我的项目 / 项目主页 live writes: the message waits for the re-read. A change that arrived says done even when the
/// answer was lost; the old state says the write failed (in our own words); a failed re-read says
/// the result is not confirmed.
@Suite struct ProjectWriteTests {
    private let done = CheinCopy(zh: "已下架，可随时重新上架", en: "Unlisted; you can relist anytime")
    private let lost = L17LiveWriteResult.failed(message: "")

    private func row(_ state: String) -> L17LiveProject {
        L17LiveProject(id: 301, kind: "topic", title: "老城厢年份线索", state: state, stateText: "", when: "", address: nil,
                       signups: 0, views: 0, invite: false)
    }

    @Test func aLostAnswerWhoseChangeArrivedSaysDone() {
        let check: L17ProjWrite.Reread = L17ProjWrite.check([row("offline")], prefix: "confirm-off-", laneID: "live-topic-301")
        #expect(check == .arrived)
        #expect(L17ProjWrite.verdict(lost, reread: check, done: done) == done)
    }

    @Test func aLostAnswerWithTheOldStateSaysFailed() {
        let check: L17ProjWrite.Reread = L17ProjWrite.check([row("running")], prefix: "confirm-off-", laneID: "live-topic-301")
        #expect(check == .unchanged)
        #expect(L17ProjWrite.verdict(lost, reread: check, done: done).zh == "操作失败，请重试")
        // A refusal says it in our own words, never the server's sentence.
        let refused = L17ProjWrite.verdict(.failed(message: " 状态已变更，请刷新 "), reread: check, done: done)
        #expect(refused.zh == "操作失败，请重试")
    }

    @Test func aFailedRereadSaysNotConfirmed() {
        let check: L17ProjWrite.Reread = L17ProjWrite.check(nil, prefix: "confirm-off-", laneID: "live-topic-301")
        #expect(check == .failed)
        #expect(L17ProjWrite.verdict(lost, reread: check, done: done).zh == "结果待确认")
        // A server "done" stays done even when the re-read fails.
        #expect(L17ProjWrite.verdict(.done, reread: .failed, done: done) == done)
    }

    @Test func aDeletedRowIsGoneFromTheReread() {
        #expect(L17ProjWrite.check([], prefix: "confirm-delete-", laneID: "live-topic-301") == .arrived)
        #expect(L17ProjWrite.check([row("running")], prefix: "confirm-delete-", laneID: "live-topic-301") == .unchanged)
    }
}
