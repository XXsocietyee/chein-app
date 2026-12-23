import Testing
@testable import L17Topics

@MainActor private func detail(id: Int, selfPlayPrice: Int?, tickets: [L17LiveTicket] = []) -> L17LiveTopic {
    L17LiveTopic(id: id, title: "Topic", subtitle: "", productType: 1, price: 29, minutes: 0, stops: 0, sold: 0, rating: 0,
                 author: "", place: "", chapters: [], soldOut: false, ended: false, signedUp: false,
                 selfPlayPrice: selfPlayPrice, tickets: tickets)
}

@MainActor @Test func freeSelfPlayDetailOffersPlayFree() {
    let topic = L17Live.remember(detail(id: 990101, selfPlayPrice: 0), detail: true)
    #expect(L17Live.offersFreeSelfPlay(topic.id))
}

@MainActor @Test func paidSelfPlayIsNotOffered() {
    let topic = L17Live.remember(detail(id: 990102, selfPlayPrice: 29), detail: true)
    #expect(!L17Live.offersFreeSelfPlay(topic.id))
}

@MainActor @Test func topicWithoutSelfPlayHidesIt() {
    let topic = L17Live.remember(detail(id: 990103, selfPlayPrice: nil), detail: true)
    #expect(!L17Live.offersFreeSelfPlay(topic.id))
}

@MainActor @Test func listRowKeepsTheDetailsSelfPlayAndSessions() {
    let ticket = L17LiveTicket(id: 5, name: "成人票", price: 29, time: "2026-12-20 14:00", remaining: 8, soldOut: false)
    let topic = L17Live.remember(detail(id: 990104, selfPlayPrice: 0, tickets: [ticket]), detail: true)
    L17Live.remember(detail(id: 990104, selfPlayPrice: nil))
    #expect(L17Live.offersFreeSelfPlay(topic.id))
    #expect(L17LiveCache.tickets[topic.id] == [ticket])
}

// Topic-detail dock: 免费开玩 only where the flow opens; no 免费报名 without a sign-up; no empty session sheet.

@Test func freeSelfPlayThatOpensIsOffered() {
    #expect(L17LiveOffer.of(freeSelfPlay: true, selfPlayOpens: true, signedOut: false, hasSessions: false) == .selfPlay)
}

@Test func closedSelfPlayIsNotOffered() {
    #expect(L17LiveOffer.of(freeSelfPlay: true, selfPlayOpens: false, signedOut: false, hasSessions: true) == .sessions)
    #expect(L17LiveOffer.of(freeSelfPlay: true, selfPlayOpens: false, signedOut: false, hasSessions: false) == .none)
}

@Test func signedOutFreeSelfPlayAsksToSignInFirst() {
    #expect(L17LiveOffer.of(freeSelfPlay: true, selfPlayOpens: false, signedOut: true, hasSessions: false) == .selfPlay)
}

@Test func topicWithoutSessionsOffersNothingToTap() {
    let offer = L17LiveOffer.of(freeSelfPlay: false, selfPlayOpens: false, signedOut: false, hasSessions: false)
    #expect(offer == .none)
    #expect(offer.title.zh == "暂无场次")
    #expect(offer.title.en == "No sessions")
    #expect(L17LiveOffer.sessions.title.zh == "查看场次")
}
