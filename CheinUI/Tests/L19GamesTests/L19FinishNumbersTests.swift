import Foundation
import Testing
@testable import L19Games

/// The finish page's large number is the lit count alone (play-session.js `finish(ended)`).
@Suite struct L19FinishNumbersTests {
    private func record(_ stations: String?) -> L19FinishRecord {
        L19FinishRecord(outcome: .cleared, dateText: nil, stationsText: stations, elapsedText: nil, score: nil, rank: nil,
                        earnedXP: nil, medalName: nil, endingQuote: nil, stamps: [], topicID: nil)
    }

    @Test func countWithoutTheTotal() {
        #expect(record("8/8").litText == "8")
        #expect(record("3 / 5").litText == "3")
        #expect(record("12/12").litText == "12")
    }

    @Test func anyOtherTextStaysAsItIs() {
        #expect(record("4").litText == "4")
        #expect(record("/5").litText == "/5")
        #expect(record(nil).litText == nil)
    }
}
