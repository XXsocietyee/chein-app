import Testing
@testable import L12Passes

/// ui-3 standard (12-23, E): a live participation starts a play only with the vetted scope L19 reads, and only while
/// it is upcoming or ongoing.
private func record(state: String, source: String = "42", topic: Bool = false, id: String = "9001") -> L12LiveRecord {
    L12LiveRecord(id: id, sourceID: source, isTopic: topic, name: "n", state: state, kind: topic ? "topic" : "activity",
                  date: "", address: "", verified: nil, voucher: false, cover: "", canCancel: false)
}

@Test func liveParticipationPlaysWithTheVettedScope() {
    #expect(L12ParticipationPlay.params(record(state: "notStarted")) == ["activityId": "42", "registrationId": "9001"])
    #expect(L12ParticipationPlay.params(record(state: "inProgress", topic: true)) == ["topicId": "42", "registrationId": "9001"])
}

/// play-session gets `registrationId` only when the record's id is plain digits (batch 29, 同行席位).
@Test func liveParticipationSendsNoRegistrationIdThatIsNotPlainDigits() {
    for id in ["", "r9001", "90 01", "-9001", "９００１"] {
        #expect(L12ParticipationPlay.params(record(state: "notStarted", id: id)) == ["activityId": "42"])
    }
}

@Test func liveParticipationThatEndedOffersNoPlay() {
    for state in ["completed", "cancelled", "refunded", "expired", "pendingPayment"] {
        #expect(L12ParticipationPlay.params(record(state: state)) == nil)
        #expect(!L12ParticipationPlay.isActive(record(state: state)))
    }
    #expect(L12ParticipationPlay.params(record(state: "notStarted", source: "")) == nil)
}

/// QA-483: a pass never played stands under 未开始 as 可使用 and can start.
@Test func liveUnusedPassIsReadyUnderNotStarted() {
    let unused = record(state: "passReady", topic: true)
    #expect(unused.tab == 1)
    #expect(L12ParticipationPlay.isActive(unused))
    #expect(L12Live.recordState("passReady").text(.zh) == "可使用")
}
