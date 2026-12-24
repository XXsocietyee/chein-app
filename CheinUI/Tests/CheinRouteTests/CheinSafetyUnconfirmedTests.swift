import Foundation
import Testing
@testable import CheinRoute

/// U10 lane (12-24): `CheinSafetyResult.unconfirmed` for a write that may have arrived, and its fixed copy.
@Suite("Safety writes with an unknown result")
struct CheinSafetyUnconfirmedTests {
    @Test func onlyALostAnswerIsUnconfirmed() {
        #expect(CheinSafety.isUnconfirmed(URLError(.timedOut)))
        #expect(CheinSafety.isUnconfirmed(URLError(.networkConnectionLost)))
        #expect(!CheinSafety.isUnconfirmed(URLError(.notConnectedToInternet)))
        #expect(!CheinSafety.isUnconfirmed(URLError(.cannotConnectToHost)))
        #expect(!CheinSafety.isUnconfirmed(URLError(.cancelled)))
        #expect(!CheinSafety.isUnconfirmed(CocoaError(.fileReadUnknown)))
    }

    @Test func copyForAnUnknownResult() {
        let block = CheinSafety.failureText(.unconfirmed)
        #expect(block.zh == "暂时无法确认结果")
        #expect(block.en == "Result not confirmed")
        #expect(CheinSafety.reportUnconfirmedTitle.zh == "暂时无法确认提交结果")
        #expect(CheinSafety.reportUnconfirmedTitle.en == "Submission not confirmed")
        #expect(CheinSafety.reportUnconfirmedLine.zh == "请在举报记录中查看")
        #expect(CheinSafety.reportUnconfirmedLine.en == "Check your reports")
        #expect(CheinSafety.reportUnconfirmedPage == "report-list")
    }

    @Test func aRefusedWriteStaysAFailure() {
        #expect(CheinSafety.failureText(.failed(message: "已举报过")).zh == "已举报过")
        #expect(CheinSafety.failureText(.failed(message: nil)).zh == "没有提交成功，请稍后再试")
        #expect(CheinSafetyResult.unconfirmed != .failed(message: nil))
    }
}
