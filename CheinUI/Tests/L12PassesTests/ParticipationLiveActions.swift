import Testing
@testable import L12Passes

/// ui-3 standard (12-23, E): a live participation starts a play only with the vetted scope L19 reads, and only while
/// it is upcoming or ongoing.
private func record(state: String, source: String = "42", topic: Bool = false) -> L12LiveRecord {
    L12LiveRecord(id: "9001", sourceID: source, isTopic: topic, name: "n", state: state, kind: topic ? "topic" : "activity",
                  date: "", address: "", verified: nil, voucher: false, cover: "", canCancel: false)
}

@Test func liveParticipationPlaysWithTheVettedScope() {
    #expect(L12ParticipationPlay.params(record(state: "notStarted")) == ["activityId": "42"])
    #expect(L12ParticipationPlay.params(record(state: "inProgress", topic: true)) == ["topicId": "42"])
}

@Test func liveParticipationThatEndedOffersNoPlay() {
    for state in ["completed", "cancelled", "refunded", "expired", "pendingPayment"] {
        #expect(L12ParticipationPlay.params(record(state: state)) == nil)
        #expect(!L12ParticipationPlay.isActive(record(state: state)))
    }
    #expect(L12ParticipationPlay.params(record(state: "notStarted", source: "")) == nil)
}
